"""
This module contains factory methods for simple rule and implementation generation
"""

load("@bazel_skylib//lib:shell.bzl", "shell")

def _powershell_literal(value):
    return "'%s'" % value.replace("'", "''")

def _powershell_array_literal(values):
    return ", ".join([_powershell_literal(value) for value in values])

def buildifier_attr_factory(*, test_rule):
    """
    Helper macro to generate a struct of attrs for use in a rule() definition.

    Args:
      test_rule: Whether or not to generate attrs for a test rule.

    Returns:
      A dictionary of attributes relevant to the rule
    """
    attrs = {
        "verbose": attr.bool(
            doc = "Print verbose information on standard error",
        ),
        "exclude_patterns": attr.string_list(
            allow_empty = True,
            doc = "A list of glob patterns matched like the find command's -path option, on all platforms. E.g. './vendor/*' to exclude the Go vendor directory. In test rules, this attribute requires the use of the no_sandbox attribute.",
        ),
        "mode": attr.string(
            default = "fix" if not test_rule else "diff",
            doc = "Formatting mode",
            values = ["check", "diff", "print_if_changed"] + ["fix"] if not test_rule else [],
        ),
        "format": attr.string(
            doc = "Diagnostics format. Buildifier always returns 0 if this is set.",
            values = ["json", "sarif", "text"],
        ),
        "lint_mode": attr.string(
            doc = "Linting mode",
            values = ["", "warn"] + ["fix"] if not test_rule else [],
        ),
        "lint_warnings": attr.string_list(
            allow_empty = True,
            doc = "all prefixed with +/- if you want to include in or exclude from the default set of warnings, or none prefixed with +/- if you want to override the default set, or 'all' for all available warnings",
        ),
        "diff_command": attr.string(
            doc = "Command to use to show diff, with mode=diff. E.g. 'diff -u'",
        ),
        "multi_diff": attr.bool(
            default = False,
            doc = "Set to True if the diff command specified by the 'diff_command' can diff multiple files in the style of 'tkdiff'",
        ),
        "add_tables": attr.label(
            mandatory = False,
            doc = "path to JSON file with custom table definitions which will be merged with the built-in tables",
            allow_single_file = True,
        ),
    }

    if test_rule:
        attrs.update({
            "srcs": attr.label_list(
                allow_files = [
                    ".bazel",
                    ".bzl",
                    ".oss",
                    ".sky",
                    "BUILD",
                    "WORKSPACE",
                ],
                doc = "A list of labels representing the starlark files to include in the test",
            ),
            "no_sandbox": attr.bool(
                default = False,
                doc = "Set to True to enable running buildifier on all files in the workspace",
            ),
            "workspace": attr.label(
                allow_single_file = True,
                doc = "Label of the WORKSPACE file; required when the no-sandbox attribute is True",
            ),
        })
    else:
        attrs.update({
            "disabled_rewrites": attr.string_list(
                allow_empty = True,
                doc = "buildifier rewrites you want to disable",
            ),
        })

    return attrs

def buildifier_impl_factory(ctx, *, test_rule):
    """
    Helper macro to generate a buildifier or buildifier_test rule.

    This macro does not depend on defaults encoded in the binary, instead
    preferring to set explicit values for each flag.

    Args:
      ctx:          The execution context.
      test_rule:    Whether or not to generate a test rule.

    Returns:
      A DefaultInfo provider
    """
    args = [
        "-mode=%s" % ctx.attr.mode,
        "-v=%s" % str(ctx.attr.verbose).lower(),
    ]

    if ctx.attr.format:
        if ctx.attr.mode != "check":
            fail("Cannot pass 'format' without 'mode = \"check\"'")
        args.append("-format=%s" % ctx.attr.format)

    if ctx.attr.lint_mode:
        args.append("-lint=%s" % ctx.attr.lint_mode)

    if len(ctx.attr.lint_warnings) > 0 and not ctx.attr.lint_mode:
        fail("Cannot pass 'lint_warnings' without a 'lint_mode'")
    if ctx.attr.lint_warnings:
        args.append("--warnings={}".format(",".join(ctx.attr.lint_warnings)))

    if ctx.attr.multi_diff:
        args.append("-multi_diff")

    if ctx.attr.diff_command:
        args.append("-diff_command=%s" % ctx.attr.diff_command)

    if not test_rule and ctx.attr.disabled_rewrites:
        args.append("-buildifier_disable={}".format(",".join(ctx.attr.disabled_rewrites)))

    exclude_patterns_str = ""
    if ctx.attr.exclude_patterns:
        if test_rule and not ctx.attr.no_sandbox:
            fail("Cannot use 'exclude_patterns' in a test rule without 'no_sandbox'")
        exclude_patterns = ["-path %s" % shell.quote(pattern) for pattern in ctx.attr.exclude_patterns]
        exclude_patterns_str = "\\( " + " -o ".join(exclude_patterns) + " \\) -prune -o "

    workspace = ""
    if test_rule and ctx.attr.no_sandbox:
        if not ctx.file.workspace:
            fail("Cannot use 'no_sandbox' without a 'workspace'")
        workspace = ctx.file.workspace.path

    if test_rule:
        toolchain = ctx.exec_groups["test"].toolchains["@buildifier_prebuilt//buildifier:toolchain"]
    else:
        toolchain = ctx.toolchains["@buildifier_prebuilt//buildifier:toolchain"]
    buildifier = toolchain.tool
    runner = toolchain._runner

    out_ext = ".bash" if runner.label.name.endswith(".bash.template") else ".bat"
    out_file = ctx.actions.declare_file(ctx.label.name + out_ext)

    if ctx.file.add_tables and out_ext == ".bash":
        args.append("-add_tables=%s" % ctx.file.add_tables.path)

    scan_workspace = not test_rule or ctx.attr.no_sandbox
    source_files = [] if scan_workspace else [file.short_path for file in ctx.files.srcs]

    substitutions = {
        "{ARGS}": shell.array_literal(args),
        "{BUILDIFIER_SHORT_PATH}": shell.quote(buildifier.short_path) if out_ext == ".bash" else buildifier.short_path,
        "{EXCLUDE_PATTERNS}": exclude_patterns_str,
        "{FORMAT}": ctx.attr.format,
        "{POWERSHELL_ADD_TABLES}": _powershell_literal(ctx.file.add_tables.short_path if ctx.file.add_tables else ""),
        "{POWERSHELL_ARGS}": _powershell_array_literal(args),
        "{POWERSHELL_BUILDIFIER}": _powershell_literal(buildifier.short_path),
        "{POWERSHELL_EXCLUDE_PATTERNS}": _powershell_array_literal(ctx.attr.exclude_patterns),
        "{POWERSHELL_WORKSPACE}": _powershell_literal(ctx.file.workspace.short_path if test_rule and ctx.attr.no_sandbox else ""),
        "{SCAN_WORKSPACE}": "$true" if scan_workspace else "$false",
        "{SOURCE_FILES}": _powershell_array_literal(source_files),
        "{VERBOSE}": str(ctx.attr.verbose).lower(),
        "{WORKSPACE}": workspace,
        "{WORKSPACE_NAME}": ctx.workspace_name,
    }
    ctx.actions.expand_template(
        template = runner.files.to_list()[0],
        output = out_file,
        substitutions = substitutions,
        is_executable = True,
    )

    runfiles = [buildifier]
    if ctx.attr.add_tables:
        runfiles.append(ctx.file.add_tables)
    if test_rule:
        runfiles.extend(ctx.files.srcs)
        if ctx.attr.no_sandbox:
            runfiles.append(ctx.file.workspace)

    return DefaultInfo(
        files = depset([out_file]),
        runfiles = ctx.runfiles(files = runfiles),
        executable = out_file,
    )
