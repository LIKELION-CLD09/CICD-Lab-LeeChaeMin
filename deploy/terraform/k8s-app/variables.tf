# variables.tf
variable "namespace" {
  description = "실습용 네임스페이스 이름"
  type        = string
  default     = "tf-lab"
}

variable "replicas" {
  description = "Pod 개수"
  type        = number
  default     = 2
}

variable "image" {
  type    = string
  default = "my-app:v1"
}