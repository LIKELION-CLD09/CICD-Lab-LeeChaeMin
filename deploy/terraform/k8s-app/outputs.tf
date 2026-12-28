# outputs.tf
output "namespace" {
  value = kubernetes_namespace.tf_lab.metadata[0].name
}

output "service_name" {
  value = kubernetes_service.my_app_svc.metadata[0].name
}

output "ingress_host" {
  value = "http://${kubernetes_ingress_v1.my_app_ingress.spec[0].rule[0].host}"
}