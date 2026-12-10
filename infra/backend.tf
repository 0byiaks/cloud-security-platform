terraform {
  backend "s3" {
    bucket       = "csp-tfstate-716769866080-euw2"
    key          = "csp/lab/terraform.tfstate"
    region       = "eu-west-2"
    encrypt      = true
    use_lockfile = true
  }
}
