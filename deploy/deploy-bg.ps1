param(
    [Parameter(Mandatory = $true)]  # Mandatory = 필수값, 안 주면 PowerShell이 입력 요구
    [string]$ImageTag,              # 배포할 이미지 태그
    [string]$ImageName = "my-app",  # 이미지 이름, 안 주면 기본값 my-app
    [int]$MaxRetries = 30,          # 헬스체크 최대 시도 횟수
    [int]$RetryIntervalSec = 2      # 헬스체크 사이 대기 시간(초)
)

$ErrorActionPreference = "Stop"     # 오류가 나면 이 자리에서 스크립트 멈추기

# $PSScriptRoot = 이 스크립트 파일이 있는 폴더
$IncFile = Join-Path $PSScriptRoot "nginx\service-env.inc"
$NetworkName = "bg-net"             # app 컨테이너와 Nginx가 함께 있는 docker 네트워크
$NginxContainer = "bg-nginx"        # 트래픽을 나눠주는 Nginx 컨테이너 이름
$FullImage = "${ImageName}:${ImageTag}"

# Nginx 설정 파일이 없으면 어느 쪽이 활성인지 알 수 없으므로 즉시 종료
if (-not (Test-Path $IncFile)) {
    Write-Error "Nginx 설정 파일을 찾을 수 없습니다: $IncFile"
    exit 1
}

# 1. 현재 활성 슬롯 감지
$CurrentConfig = Get-Content -Path $IncFile -Raw    # 파일 전ㅊ체를 한 덩어리 문자열로 읽음
if($CurrentConfig -match "app-blue") {
    $ActiveSlot = "blue"                # 지금 서비스 중인 쪽
    $IdleSlot = "green"                 # 이번에 새 버전을 올릴 쪽
    $IdlePort = 8082                    # 헬스체크용으로 호스트에 열어 줄 포트
} else {
    $ActiveSlot = "green"
    $IdleSlot = "blue"
    $IdlePort = 8081
}

$ActiveContainer = "app-$ActiveSlot"
$IdleContainer = "app-$IdleSlot"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " [Blue-Green 자동 무중단 배포 시작]" -ForegroundColor Cyan
Write-Host " - 배포 이미지  : $FullImage"
Write-Host " - 현재 활성    : $ActiveContainer"
Write-Host " - 배포 대상    : $IdleContainer (포트 $IdlePort)"
Write-Host "==========================================" -ForegroundColor Cyan

# 2. 유휴 슬롯에 새 이미지 컨테이너 기동
Write-Host "`n[1/4] 기존 유휴 컨테이너 정리 및 새 버전 기동 중..." -ForegroundColor Yellow

# Continue로 바꾸는 이유:
# - 컨테이너가 없으면 docker가 오류 메시지를 stderr로 출력
# - PowerShell 5.1은 Stop 상태에서 외부 명령의 stderr 출력을 "오류"로 보고 스크립트를 멈춤
# - "없으면 없는 대로 괜찮은" 작업이므로 이 줄만 너그럽게 넘어가게 함
$ErrorActionPreference = "Continue"
$null = docker rm -f $IdleContainer 2>$null
$ErrorActionPreference = "Stop"

# 새 버전 컨테이너 실행
docker run -d `
    --name $IdleContainer `
    --network $NetworkName `
    -p "${IdlePort}:8080" `
    -e "APP_COLOR=$IdleSlot" `
    -e "APP_VERSION=$ImageTag" `
    $FullImage | Out-Null

# $LASTEXITCODE = 방금 실행한 외부 프로그램(docker)의 종료 코드, 0이면 성공
# 이미지가 없거나 포트가 사용 중이면 여기서 걸림
if ($LASTEXITCODE -ne 0) {
    Write-Host "[실패] 컨테이너 실행에 실패했습니다. 기존 서비스($ActiveContainer)를 유지합니다." -ForegroundColor Red
    exit 1
}

# 3. 헬스체크 폴링 (/actuator/health)
Write-Host "`n[2/4] $IdleContainer 헬스체크 진행 중 (최대 ${MaxRetries}회)..." -ForegroundColor Yellow
$HealthUrl = "http://localhost:${IdlePort}/actuator/health"
$IsHealthy = $false     # 통과 여부를 기록할 깃발

for ($i = 1; $i -le $MaxRetries; $i++){
    Start-Sleep -Seconds $RetryIntervalSec  # Spring이 켜질 시간을 주고 확인
    try {
        $Response = Invoke-RestMethod -Uri $HealthUrl -TimeoutSec 2 # 응답이 2초 안에 없으면 포기하고 다음 시도로
        # Invoke-RestMethod는 JSON을 객체로 바꿔주므로 .status로 바로 접근 가능
        if ($Response.status -eq "UP") {
            Write-Host "  -> 시도 ${i}/${MaxRetries}: 헬스체크 통과 (status=UP)" -ForegroundColor Green
            $IsHealthy =$true
            break
        }
    } catch {
        # 연결 거부, 끊김, 503 등은 전부 예외로 여기 들어옴
        # "아직 준비 중"으로 보고 다음 시도
        Write-Host "  -> 시도 ${i}/${MaxRetries}: 아직 준비 중..." -ForegroundColor DarkGray
    }
}

# 헬스체크 실패 시 배포 자동 중단 및 실패 컨테이너 정리
if (-not $IsHealthy) {
    Write-Host "`n[차단] $IdleContainer 헬스체크 실패! 트래픽을 전환하지 않고 배포를 중단합니다." -ForegroundColor Red
    Write-Host "실패 컨테이너 로그 (최근 20줄):" -ForegroundColor Red
    # 원인 파악을 위해 실패 컨테이너의 마지막 로그 20줄 남김
    # 삭제하기 전에 출력해야 함 -> 지우면 로그도 사라짐
    docker logs --tail 20 $IdleContainer
    # 실패한 컨테이너 정리 (위와 같은 이유로 잠깐 Continue)
    $ErrorActionPreference = "Continue"
    $null = docker rm -f $IdleContainer 2>$null
    $ErrorActionPreference = "Stop"
    Write-Host "기존 활성 슬롯($ActiveContainer)이 중단 없이 계속 서비스됩니다." -ForegroundColor Yellow
    exit 1
}

# 4. Nginx 트래픽 전환 (ASCII 인코딩으로 BOM 방지)
Write-Host "`n[3/4] Nginx 트래픽을 $IdleContainer 로 전환 중..." -ForegroundColor Yellow
$NewDirective = "set `$service_url http://${IdleContainer}:8080;"
Set-Content -Path $IncFile -Value $NewDirective -Encoding ascii

docker exec $NginxContainer nginx -t
if ($LASTEXITCODE -ne 0) {
    Set-Content -Path $IncFile -Value $CurrentConfig.Trim() -Encoding ascii   # 원복, nginx -t가 실패했을 때 inc 파일을 원래 내용으로 되돌리는 코드
    Write-Host "[오류] Nginx 설정 검증 실패! 배포를 중단합니다." -ForegroundColor Red
    # 참고: 이 시점에 nginx는 아직 예전 설정으로 동작 중이라 서비스는 안전
    #      다만 파일은 이미 바뀌었으므로, 나중에 nginx가 재시작되면 깨진 설정을 읽게 됨
    #      -> 개선하려면 여기서 #CurrentConfig를 파일에 다시 써서 원복하는 것이 좋음
    exit 1
}

docker exec $NginxContainer nginx -s reload     # 기존 연결은 끊지 않고 새 설정으로 워커 프로세스만 교체 -> 무중단 전환의 핵심
Write-Host "  -> Nginx 무중단 리로드 완료!" -ForegroundColor Green

# 5. 전환 검증 및 이전 슬롯 정지 (빠른 롤백을 위해 삭제 대산 stop 유지)
Write-Host "`n[4/4] 전환 결과 확인 및 이전 슬롯($ActiveContainer) 정지..." -ForegroundColor Yellow
# Nginx(80번 포트)를 통해 실제 손님 경로로 요청 -> 새 버전이 응답하는지 확인
$Verify = Invoke-RestMethod -Uri "http://localhost/api/version" -TimeoutSec 3
Write-Host "  -> 현재 서비스 응답: color=$($Verify.color), version=$($Verify.version), message=$($Verify.message)" -ForegroundColor Green

# 이전 슬롯 정지 (이미 멈춰있거나 없어도 넘어가도록 Continue)
$ErrorActionPreference = "Continue"
$null = docker stop $ActiveContainer 2>$null
$ErrorActionPreference = "Stop"
Write-Host "`n[완료] 무중단 배포가 성공적으로 끝났습니다! (활성 슬롯: $IdleContainer)" -ForegroundColor Cyan
