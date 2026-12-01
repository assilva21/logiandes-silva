terraform {
  required_version = ">= 1.8.0"

  backend "s3" {
    bucket       = "logiandes-tfstate-silva"
    key          = "dev/infra.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }

  encryption {
    key_provider "pbkdf2" "clave" {
      passphrase = var.state_passphrase
    }
    method "aes_gcm" "cifrado" {
      keys = key_provider.pbkdf2.clave
    }
    state {
      method = method.aes_gcm.cifrado
    }
  }
}