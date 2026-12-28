param(
    [int]$Count = 100,
    [string]$Url = "http://localhost/api/version"
)

$v1 = 0
$v2 = 0
$err = 0

Write-Host "[$Url] 로 총 $Count 회 요청을 전송합니다..." -ForegroundColor Cyan

for ($i = 1; $i -le $Count; $i++) {
    try {
        $resp = curl.exe -s --max-time 3 $Url
        $json = $resp | ConvertFrom-Json        # JSON을 객체로 변환 (실패하면 catch로)

        switch ($json.version) {                # message가 아니라 version 값만 비교
            "v1"    { $v1++ }
            "v2"    { $v2++ }
            default { $err++ }
        }
    } catch {
        $err++                                  # 연결 실패, JSON 아님 등
    }
}

$v1Pct = [math]::Round(($v1 / $Count) * 100, 1)
$v2Pct = [math]::Round(($v2 / $Count) * 100, 1)

Write-Host "----------------------------------------"
Write-Host ("v1 (Stable) : {0,3} 회 ({1}%)" -f $v1, $v1Pct) -ForegroundColor Green
Write-Host ("v2 (Canary) : {0,3} 회 ({1}%)" -f $v2, $v2Pct) -ForegroundColor Yellow
Write-Host ("Error       : {0,3} 회" -f $err) -ForegroundColor Red
Write-Host "----------------------------------------"
