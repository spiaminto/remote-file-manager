# 열린 접속 경로

> 작성일: 26-11-28\
> 최종 수정일: 26-12-02

다른 기기나 인터넷에서 홈서버의 서비스로 들어올 수 있는 길을 모은다. 길을 새로 열거나 닫으면 이 문서를 고친다. 저장소가 공개되어 있으므로 tailnet 이름, MagicDNS 이름, IP 주소는 적지 않는다.

| 길 | 들어오는 곳 | 닿는 로컬 서비스 | 공개 범위 | 앞단 인증 | 상태 |
| --- | --- | --- | --- | --- | --- |
| Tailscale serve | tailnet 안의 기기 | `127.0.0.1:8188` | tailnet 안만(Funnel 없음) | Tailscale 계정 로그인 | 열림 |
| Tailscale serve | tailnet 안의 기기 | `127.0.0.1:5001` | tailnet 안만(Funnel 없음) | Tailscale 계정 로그인 | 열림 |
| Cloudflare Tunnel | `https://files.spiaminto.com` | `127.0.0.1:8090`(FileBrowser Quantum) | 인터넷 | Cloudflare Access(Google 로그인, 허용 이메일 하나) | 열림(26-12-02) |

## 길마다 적어 둘 것

### Tailscale serve

- 26-11-28에 `tailscale serve status`와 `tailscale funnel status`로 확인했다. Funnel로 공개한 것은 없다.
- 파일매니저(웹)에는 쓰지 않는다.

### Cloudflare Tunnel

- 26-12-02에 연결했다. 로컬에서 관리하는 터널 `remote-file-manager` 하나이고, 인그레스 규칙은 `files.spiaminto.com` → `http://127.0.0.1:8090` 하나와 그 밖의 호스트명을 404로 끝내는 규칙뿐이다(설정의 틀은 [deploy/cloudflared/config.yml](../deploy/cloudflared/config.yml)).
- cloudflared는 홈서버에서 돌며 바깥으로 연결을 맺는다. 공유기 포트는 열지 않는다.
- Access 애플리케이션 `files`가 `files.spiaminto.com` 전체를 덮는다. 로그인 방식은 Google 하나, 허용 이메일은 사용자 한 명, 세션은 24시간이다. 26-12-02에 로그인하지 않은 브라우저가 Access 로그인으로 넘어가는 것을 확인했다([implementation.md](works/26-11-27-file-manager/implementation.md)).
- FileBrowser Quantum은 `127.0.0.1`에서만 연결을 받는다. 26-11-28에 LAN 주소, Tailscale 주소, `[::1]`로는 `8090`에 닿지 않는 것을 확인했다([implementation.md](works/26-11-27-file-manager/implementation.md)).
- FileBrowser Quantum은 `Cf-Access-Authenticated-User-Email` 헤더를 그대로 믿는다. 이 길 말고는 `8090`에 닿는 길이 없어야 한다. 같은 PC의 다른 프로그램이 헤더를 꾸밀 수 있는 위험은 받아들였다.
- cloudflared와 FileBrowser Quantum은 사용자의 Windows 계정으로 도는 서비스로 돌린다([implementation.md](works/26-11-27-file-manager/implementation.md)의 "Windows 서비스"). 사용자가 등록 스크립트를 실행하기 전까지는 손으로 띄운 임시 프로세스로 돈다. 길을 닫으려면 `Cloudflared` 서비스를 멈추거나 지운다. 터널과 DNS 레코드를 지우는 것은 Cloudflare 쪽 변경이라 사용자가 정한다.
