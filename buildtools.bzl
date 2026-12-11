"""
Setup code for setting up binaries for use
"""

load("@bazel_skylib//lib:new_sets.bzl", "sets")
load("@bazel_skylib//lib:types.bzl", "types")

_TOOL_NAMES = ["buildifier", "buildozer"]
_TYPICAL_PLATFORMS = ["windows", "darwin", "freebsd", "linux"]
_TYPICAL_ARCHES = ["amd64", "arm64", "riscv64", "s390x"]
_VALID_TOOL_NAMES = sets.make(_TOOL_NAMES)

def _create_asset(name, platform, arch, version, sha256 = None):
    """Create a `struct` representing a buildtools asset.

    Args:
        name: The name of the asset (e.g. `buildifier`, `buildozer`) as a
              `string`.
        platform: The platform as a `string`. (e.g. `linux`, `darwin`)
        arch: The arch as a `string`. (e.g. `amd64`, `arm64`)
        version: The version as a `string`. (e.g. `4.2.3`)
        sha256: Optional. The sha256 as a `string`.


    Returns:
        A `struct` representing the asset to be downloaded.
    """
    if name == None:
        fail("Expected a name.")
    if platform == None:
        fail("Expected a platform.")
    if arch == None:
        fail("Expected an arch.")
    if version == None:
        fail("Expected a version.")
    if sha256 == None:
        fail("Expected a sha256.")
    if arch == "windows" and version == "riscv64":
        fail("riscv64 windows executables are not provided by buildifier/buildozer")
    if arch == "darwin" and version == "riscv64":
        fail("riscv64 darwin executables are not provided by buildifier/buildozer")
    if not sets.contains(_VALID_TOOL_NAMES, name):
        fail("Invalid asset name. {name}".format(name = name))

    return struct(
        name = name,
        platform = platform,
        arch = arch,
        version = version,
        sha256 = sha256,
    )

def _create_unique_name(asset = None, name = None, platform = None, arch = None):
    """Create a unique name from an asset or from a name/platform/arch.

    Args:
        asset: An asset `struct` as returned by `buildtools.create_asset`.
        name: A tool name (e.g. buildifier) as `string`.
        platform: A platform as `string`.
        arch: An arch as `string`.

    Returns:
        A `string` suitable for use as identifying an asset.
    """
    if asset != None:
        name = asset.name
        platform = asset.platform
        arch = asset.arch
    if name == None or platform == None or arch == None:
        fail("An asset or name/platform/arch must be specified.")

    return "{name}_{platform}_{arch}".format(
        name = name,
        platform = platform,
        arch = arch,
    )

def _asset_to_json(asset):
    """Returns the JSON representation for an asset `struct` or a `list` of asset `struct` values.

    Args:
        asset: An asset `struct` as returned by `buildtools.create_asset`.

    Returns:
        Returns a JSON `string` representation of the provided value.
    """
    return json.encode(asset)

def _asset_from_json(json_str):
    """Returns an asset `struct` or a `list` of asset `struct` values as represented by the JSON `string`.

    Args:
        json_str: A JSON `string` representing an asset or a list of assets.

    Returns:
        An asset `struct` or a `list` of asset `struct` values.
    """
    result = json.decode(json_str)
    if types.is_list(result):
        return [_create_asset(**a) for a in result]
    elif types.is_dict(result):
        return _create_asset(**result)
    fail("Unexpected result type decoding JSON string. %s" % (json_str))

def _create_assets(
        version,
        names = _TOOL_NAMES,
        platforms = _TYPICAL_PLATFORMS,
        arches = _TYPICAL_ARCHES,
        sha256_values = {}):
    """Create a `list` of asset `struct` values.

    Args:
        version: The buildtools version string.
        names: Optional. A `list` of tools to include.
        platforms: Optional. A `list` of platforms to include.
        arches: Optional. A `list` of arches to include.
        sha256_values: Optional. A `dict` of asset name to sha256.

    Returns:
        A `list` of buildtools assets.
    """
    if version == None:
        fail("Expected a version.")
    if names == None or names == []:
        fail("Expected a non-empty list for names.")
    if platforms == None or platforms == []:
        fail("Expected a non-empty list for platforms.")
    if arches == None or arches == []:
        fail("Expected a non-empty list for arches.")
    if sha256_values == None:
        sha256_values = {}

    assets = []
    for name in names:
        for platform in platforms:
            for arch in arches:
                uniq_name = _create_unique_name(
                    name = name,
                    platform = platform,
                    arch = arch,
                )

                if uniq_name not in sha256_values:
                    continue

                assets.append(_create_asset(
                    name = name,
                    platform = platform,
                    arch = arch,
                    version = version,
                    sha256 = sha256_values.get(uniq_name),
                ))
    return assets

_DEFAULT_ASSETS = _create_assets(
    version = "v10.3.0",
    names = _TOOL_NAMES,
    platforms = _TYPICAL_PLATFORMS,
    arches = _TYPICAL_ARCHES,
    sha256_values = {
        "buildifier_darwin_amd64": "3a1d2225c7f7c98a0056b854b6bb7dd284d26dc100f49ccdbbc3a68365fcf38c",
        "buildifier_darwin_arm64": "acd6c073fe7fba522e01493d624bef9ce10fb9792fc49edf8447a8e17983b2ac",
        "buildifier_freebsd_amd64": "65cb72bc979a6eead29b7a6f8fc513eb99981a463132a23309eabf22720d13f2",
        "buildifier_freebsd_arm64": "5541ad4377aa5febe30acafc37098da3c1bf7217ed4b8cc937e114e0ca6e55d5",
        "buildifier_linux_amd64": "5593d3228f4b1d81a43d6f9672dccd9c09bb760352e5c990250475f03f541e0a",
        "buildifier_linux_arm64": "fd1aac1714bd0beb9a905b780151e305ec550f0acf2e039677015f06703dea25",
        "buildifier_linux_riscv64": "20eee3a28cd1b80db5b379be933957144bb07271188fe861fd7efb45b9dff8bc",
        "buildifier_linux_s390x": "572c1cd62a432a0e31cc34fa2e2631a38d29bbe7348359f4f32adc072b534bad",
        "buildifier_windows_amd64": "65e88c94e1c332d7db7853f8c6e017af70970d732eaa0df5062af4e2992fbab3",
        "buildifier_windows_arm64": "bfe33b852eec55b5e2903effb036d78cd10c3e5dd070376ad9434719eef1f6de",
        "buildozer_darwin_amd64": "0b5b76e2482cae9210802f4b81f0ffcbc265872a46791bd4454e525710ed5ef2",
        "buildozer_darwin_arm64": "ee09954b64d60a7fc489fc03127e692f9024f8a6802496cc623c9e5a5a0f4a65",
        "buildozer_freebsd_amd64": "950e782ceeb12c8a28fd0a866f80798fc1089970b24afe8271e1220093729fe2",
        "buildozer_freebsd_arm64": "67996a544574e5d8ef8925b5dbfa20f21fc976b5b31c2e98ff73af176c701d8f",
        "buildozer_linux_amd64": "6416c0ef84c22bfc13c53ef4d3f26af3340cee0d3d34c6a1fa6837222f5e70c4",
        "buildozer_linux_arm64": "5b3d72a9056448a1de09fa5cd1c788eaaa5ff4287b26aee2604b5fb5665fd78b",
        "buildozer_linux_riscv64": "4c0f5280aace956221d43a48937e00164df5e7fa644057eaff5531328224cbe8",
        "buildozer_linux_s390x": "a80546f11a54ec087595bb27292951be835510be3725ef985774053e84da99d6",
        "buildozer_windows_amd64": "cd3c8dbf3f9cec1ad8fd8883044a32641e9f5827982937b0b6a109fdae9ddada",
        "buildozer_windows_arm64": "45b7bde67ab5c960581b84b2ebc31e9a9894b397275625fa3f08cd4fbdff4b15",
    },
)

buildtools = struct(
    create_asset = _create_asset,
    create_unique_name = _create_unique_name,
    asset_to_json = _asset_to_json,
    asset_from_json = _asset_from_json,
    create_assets = _create_assets,
    DEFAULT_ASSETS = _DEFAULT_ASSETS,
)
