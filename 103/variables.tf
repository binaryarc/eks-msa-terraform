variable "db_password" {
  description = "RDS master password. Pass it with TF_VAR_db_password."
  type        = string
  sensitive   = true
}
