variable "app_name" {
  description = "The name of the application."
  type        = string
  default     = "my-app"
}

variable "image" {
  description = "The Docker image for the application."
  type        = string
  default     = "my-app:v1"
}

variable "replicas" {
  description = "The number of replicas for the application."
  type        = number
  default     = 2
}