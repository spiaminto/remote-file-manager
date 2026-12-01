# feat(deploy): FBQ와 cloudflared를 Windows 서비스로 등록하는 스크립트를 더한다

> 작성일: 26-12-02\
> 최종 수정일: 26-12-02

GitHub PR #2(https://github.com/spiaminto/remote-file-manager/pull/2)의 본문과 같다.

## Why

파일매니저를 밖에서 쓰려면 Cloudflare Tunnel이 연결되어 있어야 하고, 재부팅해도 로그인 전에 FBQ와 cloudflared가 떠야 한다. 터널을 연결하고, 두 프로그램을 사용자의 Windows 계정으로 도는 서비스로 등록한다.

## What changed

- 두 프로그램을 서비스로 등록하고 해제하는 스크립트를 더했다(`deploy/services/`). FBQ는 WinSW로 감싸고, cloudflared는 직접 등록한다.
- cloudflared 설치 스크립트와 터널 설정의 틀을 더했다(`deploy/cloudflared/`).
- 설치·작업 기록을 `docs/operations.md`에서 작업 폴더의 `implementation.md`로 옮기고, 현재 상태 문서 `FILE-MANAGER.md`를 더했다. 코드 규칙 문서와 그 훅은 지웠다.

## Scope

- 루트는 아직 시험용 폴더다. `C:\_workspace`로 바꾸는 것은 사용자가 정한다.
- 재부팅 뒤 자동 시작은 아직 확인하지 않았다.

## Tradeoffs

- WinSW의 XML에 비밀번호를 적지 않으려고, 수동 시작으로 등록한 뒤 계정을 바꾸고 자동 시작으로 바꾼다. 중간에 실패하면 두 서비스를 지워, 시스템 계정으로 자동 시작되는 상태가 남지 않게 한다.
- `cloudflared service install`은 시스템 계정으로 등록하므로 쓰지 않았다. NSSM은 오래 갱신되지 않아 쓰지 않았다.

## Blast Radius

`files.spiaminto.com` 하나가 인터넷에 열린다. Access가 허용한 Google 계정 하나만 통과시키고, 나머지 호스트명은 터널에서 404로 끝난다.

## Verification

- 로그인하지 않은 요청과 헤더를 위조한 요청은 모두 Access 로그인으로 넘어간다(302). 허용하지 않은 Google 계정은 막힌다.
- 응답의 `cf-cache-status`가 `DYNAMIC`이다. 150MB 파일이 10MB 조각으로 끝까지 올라간다.
- 사용자가 등록 스크립트를 실행한 뒤, 두 서비스가 사용자의 계정으로 자동 시작 설정으로 돌고 터널이 서울 접속점에 연결된다.

## 요구사항 해석

요구사항은 `docs/works/26-11-27-file-manager/discussion.md`의 "요구사항" 절이다.

- **Windows 서비스:** 부팅하면 로그인 전에 뜨고, 죽으면 서비스 관리자가 다시 띄우는 것으로 해석했다(Q15).
- **사용자의 계정으로 돈다:** 서비스의 로그온 계정이 사용자의 로컬 Windows 계정이라는 뜻으로 해석했다. Q15의 이유(시스템 계정이면 올린 파일의 소유자가 시스템이 된다)대로, 등록 중에 실패해도 시스템 계정 상태가 남지 않게 했다.
- **외부 접속은 Cloudflare Tunnel과 Access:** 로컬에서 관리하는 터널 하나가 `files.spiaminto.com`만 `127.0.0.1:8090`으로 보내는 것으로 해석했다.

## 묻지 않고 정한 것

- WinSW는 며칠 된 v2.14.x 대신 2023년부터 사용된 v2.12.0으로 고정했다.
- cloudflared 서비스 이름은 기본 이름 `Cloudflared`로 두어, 나중에 `cloudflared service install`을 실행해도 연결이 하나 더 생기지 않게 했다. `--no-autoupdate`로 돌린다.
- 실패하면 10초, 10초 뒤 다시 띄우고 그 뒤로는 60초마다 띄운다. 두 서비스 사이에 의존 관계는 두지 않았다.
- 이름이 같아도 실행 파일 경로가 다른 서비스는 지우지 않고 멈춘다.
- 자격 증명 창이 `.\<사용자>`를 받지 않아, 사용자 이름만 미리 채우도록 수정했다.
- 작업 기록의 이동, `FILE-MANAGER.md`, 코드 규칙 문서와 훅의 삭제는 사용자의 지시다. 파일 이름과 위치는 메인 세션이 정했다.
- 터널 만들기와 임시 실행은 사용자의 브라우저 승인을 기다리며 이어서 해야 해서 메인 세션이 직접 했다. 스크립트와 기록은 서브에이전트가 작성했고, 다른 서브에이전트가 검토했다.
- PR #1이 병합되지 않아 PR #1의 브랜치를 기준으로 열었다. 같은 작업 폴더에 PR #1의 `pr.md`가 있어 이 본문은 `pr-2.md`에 남긴다.
- `no-comments` 점검과 `comment-sicko`는 CLAUDE.md대로 건너뛰었고, `/deslop`은 설치되어 있지 않아 건너뛰었다.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
