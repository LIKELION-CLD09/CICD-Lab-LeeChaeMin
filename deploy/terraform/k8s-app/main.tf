# Namespace: 실습 리소스를 모아둘 구역 
resource "kubernetes_namespace" "tf_lab" {
  metadata { name = "tf-lab" }  
  # 실습용 네임스페이스 이름
  // metadata { name = var.namespace }  # 변수로 지정 가능
}

# ConfigMap: 애플리케이션 환경변수 설정
resource "kubernetes_config_map" "app_config" {
  metadata {
    name      = "my-app-config"
    namespace = kubernetes_namespace.tf_lab.metadata[0].name
  }
  data = {
    APP_VERSION = "v1"              # 앱 application.yml의 ${APP_VERSION}에 매핑
    APP_ENV     = "terraform-local" # 어떤 환경에서 띄웠는지 표시 
  }
}

# Deployment: 애플리케이션 배포, Spring 앱 Pod 2개 유지 
resource "kubernetes_deployment" "my_app" {
  metadata {
    name      = "my-app"
    namespace = kubernetes_namespace.tf_lab.metadata[0].name
    labels    = { app = "my-app", managed_by = "terraform" }
    # Deployment 자체에 붙는 라벨, managed_by = "terraform"은 Terraform이 관리하는 리소스임을 표시
  }
  spec {
    replicas = 2    # ReplicaSet이 유지할 Pod 수
    // replicas = var.replicas  # 변수로 지정 가능
    selector { match_labels = { app = "my-app" } }  # 이 라벨이 붙은 Pod를 '내 Pod'로 관리
    template {      # Pod 설계도 
      metadata { labels = { app = "my-app" } }      # Selector와 일치해야 함
      spec {
        container {
          name              = "my-app"
          image             = "my-app:v1"
          // image             = var.image  # 변수로 지정 가능
          image_pull_policy = "IfNotPresent"        # minikube에 load한 로컬 이미지 사용, 없으면 pull
          port { container_port = 8080 }
          env_from {    # ConfigMap의 환경변수를 컨테이너에 주입
            config_map_ref { name = kubernetes_config_map.app_config.metadata[0].name }
          }
          readiness_probe { # Pod가 준비되었는지 확인, Ingress가 트래픽을 보내기 전에 준비 상태 확인
            http_get {
              path = "/actuator/health"
              port = 8080
            }
            initial_delay_seconds = 10
            period_seconds        = 5
          }
        }
      }
    }
  }
}

# Service: Deployment의 Pod를 묶어주는 ClusterIP 서비스(Pod 2개를 하나의 내부 주소로 묶어줌)
resource "kubernetes_service" "my_app_svc" {
  metadata {
    name      = "my-app-svc"
    namespace = kubernetes_namespace.tf_lab.metadata[0].name
  }
  spec {
    type     = "ClusterIP"          # 클러스터 내부 전용 (외부 노출은 Ingress가 담당)
    selector = { app = "my-app" }   # 이 라벨을 가진 'Ready 상태' Pod로만 요청 전달 
    port {
      name        = "http"
      port        = 80              # 서비스가 받는 포트 (Ingress는 이 포트로 보냄)
      target_port = 8080            # Pod 컨테이너가 실제로 열어놓은 포트 (Service가 Pod로 요청 전달 시 사용)
    }
  }
}

# Ingress: 외부 요청을 호스트 이름 기준으로 Service에 전달 
resource "kubernetes_ingress_v1" "my_app_ingress" {
  metadata {
    name      = "my-app-ingress"    
    namespace = kubernetes_namespace.tf_lab.metadata[0].name
  }
  spec {
    ingress_class_name = "nginx"    # ingress-nginx Controller가 이 규칙을 처리 
    rule {
      host = "tf.localhost"         # Host 헤더가 tf.localhost 인 요청에만 적용
      http {
        path {
          path      = "/"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.my_app_svc.metadata[0].name
              port { number = 80 }
            }
          }
        }
      }
    }
  }
}