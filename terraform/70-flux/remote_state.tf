data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "10-network/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "data" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "20-data/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "ci" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "30-ci/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "edge" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "40-edge/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "50-eks/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "observability" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "60-observability/terraform.tfstate"
    region = var.region
  }
}

locals {
  network       = data.terraform_remote_state.network.outputs
  data          = data.terraform_remote_state.data.outputs
  ci            = data.terraform_remote_state.ci.outputs
  edge          = data.terraform_remote_state.edge.outputs
  eks           = data.terraform_remote_state.eks.outputs
  observability = data.terraform_remote_state.observability.outputs
}
