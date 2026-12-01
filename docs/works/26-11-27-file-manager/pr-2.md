# feat(deploy): FBQ와 cloudflared를 Windows 서비스로 등록하는 스크립트를 더한다

> 작성일: 26-12-02\
> 최종 수정일: 26-12-02

GitHub PR #2(https://github.com/spiaminto/remote-file-manager/pull/2)의 본문과 같다.

## 요구사항 해석

요구사항은 `docs/works/26-11-27-file-manager/discussion.md`의 "요구사항" 절이다.

- **Windows 서비스:** 부팅하면 로그인 전에 뜨고, 죽으면 서비스 관리자가 다시 띄우는 것으로 해석했다(Q15에서 시작프로그램과 구분한 설명).
- **사용자의 계정으로 돈다:** 서비스의 로그온 계정이 사용자의 로컬 Windows 계정이라는 뜻으로 해석했다. Q15의 이유(시스템 계정이면 올린 파일의 소유자가 시스템이 된다)대로, 등록 중 실패해도 시스템 계정으로 자동 시작되는 상태가 남지 않게 했다.
- **외부 접속은 Cloudflare Tunnel과 Access:** 로컬에서 관리하는 터널 하나가 `files.spiaminto.com`만 `127.0.0.1:8090`으로 보내고, 나머지 호스트명은 404로 끝내는 것으로 해석했다.

## 묻지 않고 정한 것

- FBQ는 WinSW v2.12.0으로 감싼다. FBQ v2.1.0-stable에는 서비스 모드가 없다. NSSM은 오래 갱신되지 않아 쓰지 않았다. WinSW는 며칠 된 v2.14.x 대신 2023년부터 쓰인 v2.12.0으로 고정했다.
- cloudflared는 감싸지 않고 직접 등록한다. `cloudflared service install`은 LocalSystem으로 등록하므로 쓰지 않고, 서비스 이름은 cloudflared의 기본 이름 `Cloudflared`로 두어 나중에 그 명령을 실행해도 연결이 하나 더 생기지 않게 했다.
- 계정은 WinSW XML에 비밀번호를 적지 않도록, 먼저 수동 시작으로 등록한 뒤 `Win32_Service.Change`로 바꾸고 그다음 자동 시작으로 바꾼다. 중간에 실패하면 두 서비스를 지운다.
- 실패하면 10초, 10초 뒤 다시 띄우고 그 뒤로는 60초마다 띄운다. 두 서비스 사이에 의존 관계는 두지 않았다.
- cloudflared는 `--no-autoupdate`로 돌린다. 버전을 고정했으므로 서비스가 실행 파일을 스스로 바꾸지 않게 한다.
- 이름이 같아도 실행 파일 경로가 다른 서비스는 지우지 않고 멈춘다.
- cloudflared 설치 스크립트(`deploy/cloudflared/install.ps1`)를 더했다. 처음 설치는 메인 세션이 손으로 했고, 스크립트는 같은 절차를 남긴 것이다.
- 설치·작업 기록을 `docs/operations.md`에서 작업 폴더의 `implementation.md`로 옮기고, 현재 상태 문서 `FILE-MANAGER.md`를 최상위에 두었다(사용자의 지시). 파일 이름과 위치는 메인 세션이 정했다.
- 코드 규칙 문서와 훅을 지웠다(사용자의 지시). 이에 따라 주석 규칙도 따로 두지 않는다.
- 터널 만들기(`cloudflared tunnel login`, `create`, `route dns`)와 임시 실행은 메인 세션이 직접 했다. 사용자의 브라우저 승인을 기다리며 이어서 해야 하는 일이었다. 스크립트와 기록은 서브에이전트가 썼고, 다른 서브에이전트가 검토했다.
- PR #1이 아직 병합되지 않아 이 PR은 PR #1의 브랜치를 기준으로 연다. PR #1이 병합되면 기준을 `main`으로 바꾼다. 이 PR의 본문은 같은 작업 폴더의 `pr-2.md`에 둔다.

## 바뀐 것

- `deploy/services/install-services.ps1`, `uninstall-services.ps1`, `filebrowser-service.xml`: 두 서비스의 등록과 해제. 비밀번호는 `Get-Credential`로 받아 서비스 관리자에만 넘긴다.
- `deploy/cloudflared/install.ps1`, `config.yml`: cloudflared를 고정한 버전으로 설치하고 해시와 서명을 대조한다. `config.yml`은 터널 ID와 사용자 이름을 비운 틀이다.
- `docs/works/26-11-27-file-manager/implementation.md`: `docs/operations.md`를 옮기고, cloudflared와 터널, Windows 서비스, Cloudflare 연결 뒤 확인한 것을 더했다.
- `FILE-MANAGER.md`: 파일매니저의 현재 구성과 상태, 받아들인 위험, 알려진 문제, 남은 일.
- `docs/open-access-paths.md`: Cloudflare Tunnel을 열림(26-12-02)으로 바꿨다.
- `docs/works/26-11-27-file-manager/discussion.md`: "사용자가 할 일"에 대시보드 값과 완료 표시를 넣었다.
- `docs/CONVENTIONS.md`, `.claude/hooks/require-conventions.cjs`, `.claude/settings.json`의 훅 등록, `CLAUDE.md`의 관련 줄을 지웠다.

## 증명

터널을 연결하고 FBQ와 cloudflared를 임시 프로세스로 띄운 상태에서 확인했다.

- 로그인하지 않은 요청과, 로그인 헤더를 위조한 요청은 모두 Access 로그인으로 넘어간다(302). FBQ에 닿지 않는다.
- 사용자가 브라우저로 확인했다. 허용하지 않은 Google 계정은 막히고 허용한 계정만 들어간다. 응답의 `cf-cache-status`는 `DYNAMIC`이다. 150MB 파일이 10MB 조각으로 끝까지 올라간다.
- cloudflared는 서울 접속점 두 곳에 연결 네 개를 맺는다.
- 서비스 스크립트: 구문 검사와 ASCII 검사를 통과했다. WinSW를 빈 임시 폴더에 내려받아 해시를 대조했고 XML을 읽는다. 관리자 권한 없이 실행하면 거부한다. 이름이 같은 다른 서비스(Spooler)는 지우지 않는다.

사용자가 관리자 PowerShell에서 등록 스크립트를 실행한 뒤 확인했다.

- 두 서비스 모두 `Running`, `Auto`이고 계정은 사용자의 로컬 계정이다.
- `127.0.0.1:8090`이 열려 있고, 서비스로 뜬 cloudflared가 서울 접속점에 연결 네 개를 맺는다. 밖에서 `files.spiaminto.com`은 Access 로그인으로 넘어간다.
- 자격 증명 창이 미리 채운 `.\<사용자>`를 받지 않아, 사용자 이름만 미리 채우도록 고쳤다.

확인하지 못한 것: 재부팅 뒤 자동 시작, 등록이 실패했을 때 되돌리기.

## 건너뛴 것

- `no-comments` 점검과 `comment-sicko`: CLAUDE.md "pstack 운용"대로 돌리지 않는다.
- `/deslop`: `cursor-team-kit`이 설치되어 있지 않다.

## 다음 단위

- 사용자가 재부팅해 로그인 전에 두 서비스가 뜨는지 확인한다.
- 사용자가 루트를 `C:\_workspace`로 바꿀지 정한다.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
