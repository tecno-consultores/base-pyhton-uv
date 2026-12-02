variable "IMAGE" {
  default = "sinfallas/base-python-uv"
}

variable "LATEST_VERSION" {
  default = "3.15"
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

variable "BUILD_DATE" {
  default = ""
}

group "default" {
  targets = ["python"]
}

target "python" {
  name = "python-${replace(version, ".", "-")}"
  matrix = {
    version = ["3.11", "3.12", "3.13", "3.14", "3.15"]
  }
  context    = "."
  dockerfile = "Dockerfile"
  platforms  = ["linux/amd64", "linux/arm64"]
  pull       = true
  args = {
    PY_VERSION          = version
    BASE_RUNTIME_DISTRO = BASE_RUNTIME_DISTRO
    UV_VERSION          = UV_VERSION
    RUFF_VERSION        = RUFF_VERSION
    BUILD_DATE          = BUILD_DATE != "" ? BUILD_DATE : timestamp()
  }
  tags = version == LATEST_VERSION ? [
    "${IMAGE}:${version}",
    "${IMAGE}:latest",
  ] : [
    "${IMAGE}:${version}",
  ]
}
