terraform {
  required_version = ">= 1.5.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0.2"
    }
  }
}

# Windows Docker Desktop은 Named Pipe 경로를 명시해야 안정적으로 연결됨 
provider "docker" {
  host = "npipe:////./pipe/docker_engine"
  // host = "npipe:////./pipe/docker_engine": Docker Provider 기본값은 Linux 소켓(unix:///var/run/docker.sock)이므로,
  // Windows Docker Deskktop 환경에서는 Named Pipe 경로를 명시해야 안정적으로 연결됨
}

# 1. 전용 Docker Network 생성
resource "docker_network" "lab_net" {
  name = "tf-docker-demo-net"
}

# 2. Nginx 이미지 풀(Pull)
resource "docker_image" "nginx" {
  name         = "nginx:1.27-alpine"
  keep_locally = true
}

# 3. Nginx 컨테이너 실행
resource "docker_container" "web" {
  name  = "tf-nginx-demo"
  image = docker_image.nginx.image_id

  // docker_conatiner.web 안에서 docker_image.nginx.image_id와 docker_network.lab_net.name을 참조
  // 덕분에 Terraform이 자동으로 네트워크/이미지 생성 -> 컨테이너 실행 순서를 계산
  ports {
    internal = 80
    external = 8089
  }

  networks_advanced {
    name = docker_network.lab_net.name
  }
}

output "container_id" {
  description = "생성된 Nginx 컨테이너 ID"
  value       = docker_container.web.id
}

output "service_url" {
  description = "브라우저 접속 주소"
  value       = "http://localhost:8089"
}