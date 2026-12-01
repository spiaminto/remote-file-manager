# 파일매니저(웹) 현재 상태

> 작성일: 26-12-02\
> 최종 수정일: 26-12-02

파일매니저(웹)가 지금 어떻게 구성되어 어떤 상태로 돌고 있는지를 적는다. 상태가 바뀌면 이 문서를 고친다. 왜 그렇게 정했는지는 계획 문서에, 어떻게 설치하고 확인했는지는 작업 기록에 있다(맨 아래 "문서").

## 한눈에

- 주소: `https://files.spiaminto.com`
- 로그인: Cloudflare Access의 Google 로그인. 허용 이메일은 사용자 한 명, 세션은 24시간이다.
- 루트: `C:\_workspace`(소스 이름 `C-workspace`)와 `E:\workspace`(`E-workspace`) 두 곳이다(26-12-02 사용자 결정). 시험용 폴더는 더 이상 루트가 아니다.
- 실행: FBQ와 cloudflared가 사용자의 Windows 계정으로 도는 Windows 서비스로 돈다(26-12-02 등록). 재부팅 뒤 자동으로 뜨는지는 아직 확인하지 않았다.

## 구성

```
브라우저 ─▶ Cloudflare (Access 로그인, 캐시 우회) ─▶ Tunnel ─▶ cloudflared (홈서버) ─▶ FBQ 127.0.0.1:8090 ─▶ 루트 폴더
```

| 구성 요소 | 버전 | 위치 | 상태 |
| --- | --- | --- | --- |
| FileBrowser Quantum(FBQ) | v2.1.0-stable | `C:\_Utility\filebrowser-quantum\` | 서비스 `FileBrowserQuantum`으로 실행 중 |
| cloudflared | 2026.11.2 | `C:\_Utility\cloudflared\` | 서비스 `Cloudflared`로 실행 중. 터널 `remote-file-manager` |
| WinSW(FBQ 서비스 래퍼) | v2.12.0 | `C:\_Utility\filebrowser-quantum\service\` | 설치됨 |
| Windows 서비스 `FileBrowserQuantum`, `Cloudflared` | | 사용자의 Windows 계정으로 돈다 | 등록됨, 자동 시작 |
| Cloudflare DNS | | `spiaminto.com` 네임서버를 가비아에서 옮겼다 | `files`는 터널로 프록시, 기존 서브도메인은 DNS only |
| Cloudflare Access | | Zero Trust Free 플랜, 애플리케이션 `files` | 동작 확인 |
| Cloudflare Cache Rule | | `files.spiaminto.com` 전체 캐시 우회 | 동작 확인(`DYNAMIC`) |

## 기능과 권한

- 탐색, 업로드(10MB 조각), 내려받기, 폴더 zip 내려받기, 파일 이름 검색, 텍스트·마크다운 편집, 새 폴더, 이름 바꾸기, 이동을 할 수 있다.
- 삭제, 공유 링크, WebDAV는 꺼져 있다. 관리자 계정은 없다.
- `.env*`, `.git`, `*.properties`는 목록과 검색에서 숨긴다.

## 받아들인 위험

- 숨긴 파일도 정확한 경로로 받거나 폴더 zip으로 받으면 받아진다.
- FBQ는 `Cf-Access-Authenticated-User-Email` 헤더를 그대로 믿는다. 같은 PC의 다른 프로그램은 이 헤더를 꾸며 `127.0.0.1:8090`에 들어올 수 있다.
- Cloudflare가 TLS를 풀어 내용을 볼 수 있다.

## 알려진 문제

- 무료 요금제라 Cloudflare 접속점이 국내가 아니라 오사카나 홍콩으로 잡힌다. 26-12-02에 받은 속도는 초당 3MB 안팎이었다.
- 업로드할 때 `GET /api/quotas`가 403으로 실패한다. 관리자 전용 API라서이며, 화면이 무시하고 업로드를 계속하므로 동작에는 영향이 없다.

## 남은 일

- 재부팅해 로그인 전에 두 서비스가 뜨고 밖에서 열리는지 확인한다.
- 사용자가 루트 변경을 서비스에 적용한다(관리자 PowerShell, 작업 기록의 "루트 바꾸기 (26-12-02)"). 적용하기 전까지 서비스는 시험용 폴더를 루트로 돈다.

## 문서

- 계획과 요구사항: [docs/works/26-11-27-file-manager/discussion.md](docs/works/26-11-27-file-manager/discussion.md)
- 설치·작업 기록: [docs/works/26-11-27-file-manager/implementation.md](docs/works/26-11-27-file-manager/implementation.md)
- 열린 접속 경로: [docs/open-access-paths.md](docs/open-access-paths.md)
- 설정과 스크립트: [deploy/](deploy/)
