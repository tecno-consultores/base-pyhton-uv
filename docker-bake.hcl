variable "IMAGE" {
  default = "sinfallas/base-python-uv"
}

variable "LATEST_VERSION" {
  default = "3.15"
}

variable "PY_VERSIONS" {
  default = "3.11,3.12,3.13,3.14,3.15"
}

variable "BASE_RUNTIME_DISTRO" {
  default = "slim-trixie"
}

variable "UV_VERSION" {
  default = "latest"
}

variable "RUFF_VERSION" {
  default = "latest"
}

variable "HOST_PLATFORM" {
  default = "linux/amd64"
}

variable "PLATFORMS" {
  default = "linux/amd64,linux/arm64"
}

variable "BUILD_DATE" {
  default = ""
}

group "default" {
  targets = ["validate"]
}

target "_common" {
  context    = "."
  dockerfile = "Dockerfile"
  pull       = true
  args = {
    BASE_RUNTIME_DISTRO = BASE_RUNTIME_DISTRO
    UV_VERSION          = UV_VERSION
    RUFF_VERSION        = RUFF_VERSION
    BUILD_DATE          = BUILD_DATE != "" ? BUILD_DATE : timestamp()
  }
}

target "validate" {
  inherits = ["_common"]
  name     = "validate-${replace(version, ".", "-")}"
  matrix = {
    version = split(",", PY_VERSIONS)
  }
  args = {
    PY_VERSION = version
  }
  platforms = [HOST_PLATFORM]
  tags      = ["${IMAGE}:validate-${version}"]
  output    = ["type=docker,compression=uncompressed"]
}

target "validate-arm64" {
  inherits  = ["_common"]
  platforms = ["linux/arm64"]
  args = {
    PY_VERSION = LATEST_VERSION
  }
  tags   = ["${IMAGE}:validate-arm64-${LATEST_VERSION}"]
  output = ["type=docker,compression=uncompressed"]
}

target "release" {
  inherits = ["_common"]
  name     = "python-${replace(version, ".", "-")}"
  matrix = {
    version = split(",", PY_VERSIONS)
  }
  args = {
    PY_VERSION = version
  }
  platforms = split(",", PLATFORMS)
  tags = version == LATEST_VERSION ? [
    "${IMAGE}:${version}",
    "${IMAGE}:latest",
  ] : [
    "${IMAGE}:${version}",
  ]
}
