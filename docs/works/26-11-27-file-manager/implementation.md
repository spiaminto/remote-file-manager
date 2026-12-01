# 설치·작업 기록

> 작성일: 26-11-28\
> 최종 수정일: 26-12-02

파일매니저(웹)로 쓰는 FileBrowser Quantum(FBQ)과 cloudflared를 홈서버에 어떻게 설치했고, 서비스로 어떻게 돌리며, 무엇을 어떻게 확인했는지 적는다. 요구사항은 [discussion.md](discussion.md)의 "요구사항" 절이다.

## 현재 상태

- FBQ v2.1.0-stable을 설치했고, 시험용 폴더를 루트로 로컬 시험을 마쳤다.
- cloudflared 2026.11.2를 설치하고 터널 `remote-file-manager`를 만들어 `files.spiaminto.com`에 연결했다. 26-12-02에 밖에서 Access 로그인을 거쳐 열리는 것을 확인했다. 아래 "확인한 것 (26-12-02, Cloudflare 연결 뒤)" 참고.
- 두 프로그램을 사용자의 Windows 계정으로 도는 서비스(`FileBrowserQuantum`, `Cloudflared`)로 등록했다([deploy/services/](../../../deploy/services/)). 26-12-02에 사용자가 관리자 PowerShell에서 등록 스크립트를 실행했다. 재부팅 뒤 자동으로 뜨는지는 아직 확인하지 않았다.
- 루트는 `C:\_workspace`와 `E:\workspace` 두 곳이다(26-12-02 사용자 결정). 아래 "루트 바꾸기 (26-12-02)" 참고.

## 설치한 것과 위치

| 항목 | 위치 | 비고 |
| --- | --- | --- |
| 실행 파일 | `C:\_Utility\filebrowser-quantum\filebrowser.exe` | v2.1.0-stable의 `filebrowser.exe`(Windows amd64), 28,762,112바이트 |
| 설정 | `C:\_Utility\filebrowser-quantum\config.yaml` | 저장소의 [deploy/fbq/config.yaml](../../../deploy/fbq/config.yaml)을 복사한 것이다. 설치 폴더에서 고치지 않는다 |
| DB | `C:\_Utility\filebrowser-quantum\data\filebrowser.sqlite` | 처음 켤 때 만들어진다. 사용자, 권한, 세션 서명 키가 들어간다 |
| 캐시·색인 | `C:\_Utility\filebrowser-quantum\cache\` | 썸네일, 검색 색인(`sql\index_all.db`), 내려받기 임시 파일 |
| 루트 | `C:\_workspace`(소스 `C-workspace`), `E:\workspace`(소스 `E-workspace`) | 26-12-02부터. 아래 "루트 바꾸기 (26-12-02)" 참고 |
| 시험용 폴더 | `C:\_Utility\filebrowser-quantum\sandbox\` | 26-12-01까지의 루트. 지금은 시험 인스턴스를 띄울 때만 쓴다. 아래 "시험용 폴더" 참고 |
| 서비스 래퍼 | `C:\_Utility\filebrowser-quantum\service\filebrowser-service.exe`, `.xml` | WinSW v2.12.0과 그 설정. [install-services.ps1](../../../deploy/services/install-services.ps1)이 놓는다 |
| FBQ 로그 | `C:\_Utility\filebrowser-quantum\logs\` | 서비스로 돌 때의 FBQ 출력. 아래 "Windows 서비스" 참고 |
| cloudflared | `C:\_Utility\cloudflared\cloudflared.exe` | 2026.11.2의 `cloudflared-windows-amd64.exe`, 55,470,800바이트 |
| 터널 설정 | `C:\_Utility\cloudflared\config.yml` | 저장소의 틀 [deploy/cloudflared/config.yml](../../../deploy/cloudflared/config.yml)에 터널 ID와 사용자 이름을 채운 것이다. 저장소에는 틀만 둔다 |
| 터널 자격 증명 | `%USERPROFILE%\.cloudflared\<터널 ID>.json`, `cert.pem` | 비밀값이다. 열거나 복사하지 않는다 |
| cloudflared 로그 | `C:\_Utility\cloudflared\logs\cloudflared.log` | 서비스로 돌 때의 로그. 손으로 띄운 임시 실행의 로그는 `C:\_Utility\cloudflared\cloudflared.log`에 남아 있고, 지워도 된다 |

DB와 캐시, 로그는 루트 밖에 있으므로 앱 화면에 보이지 않는다.

### 내려받은 파일의 검증

- 내려받은 곳: `https://github.com/gtsteffaniak/filebrowser/releases/download/v2.1.0-stable/filebrowser.exe`
- 릴리스에는 체크섬 파일이 따로 없다. 대신 GitHub가 릴리스 자산마다 SHA-256 다이제스트를 공개한다(`gh api repos/gtsteffaniak/filebrowser/releases/tags/v2.1.0-stable`의 `assets[].digest`).
- 공개된 값과 내려받은 파일의 SHA-256이 같다: `653637B683BE14633D1FA8FB3E79D066A0D048F2FD17A5D8989649B68C57E2B4`
- 실행 파일에는 Authenticode 서명이 없다(`Get-AuthenticodeSignature` 결과 `NotSigned`). 검증은 위의 해시 대조뿐이다.

## 설치 방법

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\fbq\install.ps1
```

[install.ps1](../../../deploy/fbq/install.ps1)은 다음을 한다.

1. FBQ가 설치 폴더의 실행 파일로 돌고 있으면 멈추라고 하고 끝낸다.
2. 설치 폴더와 `data`, `cache`, `sandbox` 폴더를 만든다.
3. 설치된 실행 파일의 해시가 고정한 값과 같으면 내려받지 않는다. 다르거나 없으면 새로 만든 빈 임시 폴더에 내려받아 해시를 대조하고, 같을 때만 설치 폴더로 복사한다. 다르면 아무것도 설치하지 않고 실패한다.
4. 저장소의 `config.yaml`을 설치 폴더로 복사한다.

버전을 올릴 때는 스크립트의 `$Version`과 `$ExpectedSha256`을 함께 바꾼다. 서비스 등록과 시험용 폴더의 예시 파일은 이 스크립트가 하지 않는다. FBQ가 서비스로 돌고 있으면 1번에서 멈추므로, 설정을 바꾸거나 버전을 올릴 때는 관리자 PowerShell에서 `Stop-Service FileBrowserQuantum`, 이 스크립트, `Start-Service FileBrowserQuantum` 순서로 한다.

26-11-28에 확인한 것: 처음 실행에서 내려받기와 해시 대조가 통과했다. 다시 실행하면 내려받지 않고 설정만 복사했다. 해시 값을 일부러 틀리게 바꾼 사본을 다른 폴더로 실행하면 "SHA-256 mismatch"로 실패하고 실행 파일이 남지 않았다.

## 설정

설정의 원본은 [deploy/fbq/config.yaml](../../../deploy/fbq/config.yaml)이다. FBQ는 알 수 없는 키가 있으면 시작하지 않으므로(`yaml.DisallowUnknownField`), 시작했다는 것 자체가 키 이름이 맞다는 확인이 된다.

| 요구사항 | 설정 키 | 확인한 곳 |
| --- | --- | --- |
| `127.0.0.1:8090`에서만 받는다 | `http.listen: "127.0.0.1"`, `http.port: 8090` | [HTTP 문서](https://filebrowserquantum.com/en/docs/configuration/http/), 소스 `backend/pkg/settings/structs.go`의 `Http.ListenAddress`(`json:"listen"`, 기본값 `0.0.0.0`) |
| 루트는 `C:\_workspace`와 `E:\workspace` | `server.sources`의 두 항목. 두 항목의 `config`는 같다 | [Sources 문서](https://filebrowserquantum.com/en/docs/configuration/sources/) |
| Access 헤더를 믿는 프록시 인증 | `auth.methods.proxy.enabled: true`, `auth.methods.proxy.header: "Cf-Access-Authenticated-User-Email"` | [프록시 인증 문서](https://filebrowserquantum.com/en/docs/configuration/authentication/proxy/), 소스 `backend/pkg/settings/auth.go`의 `ProxyAuthConfig` |
| 비밀번호 로그인 없음 | `auth.methods.password.enabled: false` | 소스 `backend/pkg/settings/config.go`의 `setupAuth`. 비밀번호 로그인의 기본값은 켜짐이라 명시적으로 끈다. 끄면 `backend/internal/state/quick_setup.go`가 admin 계정을 만들지 않는다 |
| 삭제 금지, 그 밖의 파일 조작 허용 | `server.sources[0].config.defaultPermissions`의 `view`, `download`, `modify`, `create`를 `true`, `delete`를 `false` | 소스 `backend/internal/database/users/users.go`의 `SourceFilePermissions`, 권한 검사는 `backend/internal/web/resource.go` |
| 공유 링크 없음 | `userDefaults.account.permissions.share: false`, `server.sources[0].config.private: true` | Sources 문서의 `private`("no sharing permitted"), 소스 `structs.go`의 `UserDefaultsAccountPermissions` |
| `.env*`, `.git`, `*.properties` 숨김 | `server.sources[0].config.rules`의 `fileStartsWith: ".env"`, `folderName: ".git"`, `fileName: ".git"`, `fileEndsWith: ".properties"` | [조건 규칙 문서](https://filebrowserquantum.com/en/docs/advanced/source-configuration/conditional-rules/), 소스 `backend/pkg/indexing/indexingFiles.go`의 `IsViewable`, `ShouldSkip` |
| 업로드 조각 크기 10MB | 설정하지 않는다(기본값) | 소스 `config.go`의 `UploadChunkSize: 10`. 만들어진 사용자의 `fileLoading.uploadChunkSizeMb`가 10이다 |
| DB와 데이터는 루트 밖 | `server.database.path`, `server.cacheDir` | 소스 `structs.go`의 `Database.Path`, `Server.CacheDir` |

요구사항 밖에서 정한 것: `http.disableWebDAV: true`로 WebDAV를 껐다. 요구사항에 없는 접근 경로라서다.

권한 이름과 조작의 대응은 소스에서 확인했다. 새 폴더와 새 파일 업로드는 `create`, 이름 바꾸기와 이동은 `modify`, 같은 이름 덮어쓰기와 편집 저장은 `modify`, 삭제는 `delete`, 내려받기와 zip은 `download`가 필요하다.

### 설정을 바꿀 때 알아 둘 것

- `defaultPermissions`는 프록시 인증으로 사용자가 처음 만들어질 때 그 사용자에게 들어간다. 이미 만들어진 사용자의 권한은 이 값을 바꿔도 그대로다(소스 `backend/internal/web/auth.go`의 `getOrCreateAuthenticatedUser`).
- 숨김 규칙의 이름 비교는 대소문자를 구분한다(`strings.HasPrefix`, `strings.HasSuffix`). `.ENV`나 `x.PROPERTIES`는 숨겨지지 않는다.
- 설정 파일이 있는 폴더의 `*-config.yaml`도 함께 읽힌다(소스 `backend/pkg/settings/yaml.go`). 설치 폴더에 다른 YAML을 두지 않는다.
- 관리자(admin) 계정은 없다. 프록시 인증으로 만들어지는 사용자는 관리자가 아니므로 화면에서 설정과 권한을 바꾸지 못한다. 관리자가 필요하면 `filebrowser.exe -c <config> user promote <사용자>`로 올릴 수 있다(소스 `backend/cmd/kong.go`, 시험하지 않았다).

## cloudflared와 터널

### 설치와 검증

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\cloudflared\install.ps1
```

[deploy/cloudflared/install.ps1](../../../deploy/cloudflared/install.ps1)은 FBQ의 설치 스크립트와 같은 방식으로 고정한 릴리스를 새 빈 임시 폴더에 내려받아 검증한 뒤 `C:\_Utility\cloudflared\cloudflared.exe`로 복사하고 `logs` 폴더를 만든다. `config.yml`은 만들지도 덮어쓰지도 않는다. cloudflared가 그 실행 파일로 돌고 있으면 멈추라고 하고 끝낸다.

- 내려받은 곳: `https://github.com/cloudflare/cloudflared/releases/download/2026.11.2/cloudflared-windows-amd64.exe`
- SHA-256: `555B46C85582461D189CAC30D14AD05480D612613801BE9F110B8CE08C5B2113`. GitHub가 공개하는 릴리스 자산 다이제스트(`assets[].digest`)와 릴리스 본문의 SHA256 목록에 같은 값이 있다. 둘 다 같은 릴리스 페이지에서 나온 값이다.
- Authenticode 서명: `Valid`, 서명자 `CN="Cloudflare, Inc."`(발급자 DigiCert Trusted G4 Code Signing RSA4096 SHA384 2021 CA1). 릴리스 페이지와 독립된 확인은 이 서명이다. 스크립트는 해시와 서명을 모두 확인한다.

26-12-02에 확인한 것: 스크립트를 빈 임시 폴더로 실행하면 내려받기, 해시 대조, 서명 확인이 통과하고 `config.yml`이 없다는 안내를 낸다. 다시 실행하면 내려받지 않는다.

### 터널 만들기

에이전트가 26-12-02에 만들었다. 다시 만들 때는 아래 순서로 한다. `<터널 ID>`는 `tunnel create`가 출력하는 ID, `<사용자>`는 Windows 사용자 폴더 이름이다.

```powershell
$cf = 'C:\_Utility\cloudflared\cloudflared.exe'
& $cf tunnel login                                          # 브라우저에서 spiaminto.com을 골라 승인한다. %USERPROFILE%\.cloudflared\cert.pem이 생긴다
& $cf tunnel create remote-file-manager                     # %USERPROFILE%\.cloudflared\<터널 ID>.json이 생긴다
& $cf tunnel route dns remote-file-manager files.spiaminto.com   # files CNAME을 <터널 ID>.cfargotunnel.com으로 만든다
# deploy\cloudflared\config.yml을 C:\_Utility\cloudflared\config.yml로 복사하고 <TUNNEL_ID>, <WINDOWS_USER>를 채운다
& $cf tunnel --config C:\_Utility\cloudflared\config.yml ingress validate   # OK가 나와야 한다
```

- 터널은 로컬에서 관리하는(locally-managed) 터널이다. 인그레스 규칙은 대시보드가 아니라 `config.yml`에 있다.
- `cert.pem`은 터널을 만들고 지우고 DNS를 잇는 관리 명령에만 쓰인다. `tunnel run`은 `config.yml`의 `credentials-file`만 읽는다. 둘 다 비밀값이며 저장소에 넣지 않는다.
- 서비스는 사용자의 계정으로 돌고, 자격 증명 파일은 `config.yml`에 적은 절대 경로로 읽는다. 그 파일은 사용자 자신의 프로필 아래에 있으므로 권한을 따로 주지 않는다.

## Windows 서비스

요구사항은 FBQ와 cloudflared를 사용자의 Windows 계정으로 도는 서비스로 돌리는 것이다(Q15). 시스템 계정(LocalSystem)으로 돌리면 올린 파일의 소유자가 시스템이 된다.

### 방식을 고른 이유

| 프로그램 | 방식 | 이유 |
| --- | --- | --- |
| FBQ | WinSW v2.12.0으로 감싼다. 서비스 이름 `FileBrowserQuantum` | FBQ v2.1.0-stable에는 서비스 모드가 없다. `filebrowser.exe --help`의 명령은 `version`, `setup`, `set rule`, `user set`, `user promote`뿐이다. 서비스 제어 프로토콜을 모르는 실행 파일을 서비스로 바로 등록하면 서비스 관리자가 시작 응답을 기다리다 실패로 처리한다 |
| cloudflared | 감싸지 않고 직접 등록한다. 서비스 이름 `Cloudflared` | cloudflared는 서비스 제어 프로토콜을 스스로 구현한다(소스 `cmd/cloudflared/windows_service.go`). 다만 `cloudflared service install`은 계정을 지정하지 않아 LocalSystem으로 등록하고, 인자 없이 등록하므로 설정을 시스템 프로필의 기본 위치에서 찾는다. 그래서 스크립트가 같은 실행 파일을 인자와 함께 직접 등록하고 계정을 바꾼다. 서비스 이름을 cloudflared가 쓰는 이름과 같게 두어, 나중에 `cloudflared service install`을 실행해도 "이미 있다"로 끝나고 LocalSystem 연결이 하나 더 생기지 않게 했다 |

- WinSW를 고른 이유: 설정이 XML 파일 하나라 저장소에 둘 수 있고, 실패 시 재시작과 로그 돌리기를 설정으로 정한다. NSSM은 마지막 정식 릴리스가 2014년이라(에이전트의 지식, 이번에 확인하지 않았다) 쓰지 않았다.
- v2.12.0을 고른 이유: 2023-01-28에 나온 뒤 2026-11까지 2.x의 마지막 릴리스였다. 그 뒤 v2.13.0(26-11-15, 본문이 "largely experimental"이라고 적는다), v2.14.0(26-11-23), v2.14.2(26-11-29)가 연달아 나왔고 v2.14.0의 회귀를 v2.14.1과 v2.14.2가 고쳤다. 며칠 된 릴리스보다 오래 쓰인 것을 골랐다.
- WinSW의 해시: v2.12.0의 릴리스 자산에는 GitHub 다이제스트가 없고(다이제스트 기능보다 먼저 나온 릴리스다) Authenticode 서명도 없다(`NotSigned`). 고정한 값 `05B82D46AD331CC16BDC00DE5C6332C1EF818DF8CEEFCD49C726553209B3A0DA`는 Scoop main 버킷의 `bucket/winsw.json`이 2023-01-28 커밋(`5ea81de909`)에 기록한 `WinSW-x64.exe`의 값이고, 26-12-02에 내려받은 파일과 같다. 이 대조는 파일이 2023-01-28 이후 바뀌지 않았다는 것만 보여 준다. 출처는 결국 같은 GitHub 릴리스 자산이다.
- 계정을 넣는 방법: WinSW의 `<serviceaccount>`는 비밀번호를 XML에 적어야 한다. `install /p`는 콘솔에서 묻지만, v2.12.0 소스(`src/WinSW/Program.cs`)를 보면 그때 "서비스로 로그온" 권한을 입력한 계정이 아니라 XML의 계정에 주려 한다. 그래서 스크립트는 두 서비스를 먼저 LocalSystem, 수동 시작으로 등록하고, `Get-Credential`로 받은 비밀번호를 `Win32_Service.Change`로 서비스 관리자에 넘겨 계정을 바꾼 뒤에야 자동 시작으로 바꾼다. 중간에 실패하면 LocalSystem 서비스가 부팅 때 뜨는 일이 없도록 두 서비스를 지운다. "서비스로 로그온" 권한(`SeServiceLogonRight`)은 스크립트가 `LsaAddAccountRights`로 준다. 비밀번호는 화면에 찍거나 파일에 쓰지 않는다.

### 설정

| 항목 | FBQ(`FileBrowserQuantum`) | cloudflared(`Cloudflared`) |
| --- | --- | --- |
| 설정 원본 | [deploy/services/filebrowser-service.xml](../../../deploy/services/filebrowser-service.xml) | [install-services.ps1](../../../deploy/services/install-services.ps1)의 `$CfBinPath` |
| 실행 | `filebrowser.exe -c "C:\_Utility\filebrowser-quantum\config.yaml"`, 작업 폴더는 설치 폴더 | `cloudflared.exe tunnel --config "C:\_Utility\cloudflared\config.yml" --no-autoupdate --log-directory "C:\_Utility\cloudflared\logs" run` |
| 시작 | 자동(부팅하면 로그인 전에 뜬다). XML에는 수동으로 적고, 스크립트가 계정을 바꾼 뒤 자동으로 바꾼다 | 자동. 수동으로 만들고 같은 순서로 바꾼다 |
| 계정 | 사용자의 Windows 계정 | 사용자의 Windows 계정 |
| 실패하면 | 10초, 10초 뒤 다시 띄우고 그 뒤로는 60초마다. 하루 동안 실패가 없으면 횟수를 지운다 | 같다(`sc.exe failure`). `failureflag 1`로 cloudflared가 오류로 스스로 끝날 때도 다시 띄운다 |
| 멈출 때 | Ctrl+C를 보내고 30초 안에 끝나지 않으면 강제로 끝낸다 | cloudflared가 진행 중인 요청을 마치고 끝난다(기본 유예 30초) |
| 로그 | `logs\filebrowser-service.out.log`, `.err.log`(10MB마다 돌리고 8개까지), WinSW 자신의 `filebrowser-service.wrapper.log` | `logs\cloudflared.log`(1MB마다 돌리고 5개까지, cloudflared 기본값) |

- `--no-autoupdate`: 버전을 고정하므로 서비스가 스스로 실행 파일을 바꾸지 않게 한다.
- `--log-directory`: `--logfile`은 파일을 돌리지 않아 계속 커진다.
- 두 서비스 사이에 의존 관계를 두지 않았다. FBQ가 뜨기 전에 들어온 요청은 cloudflared가 502로 답할 뿐이고, 의존 관계를 두면 FBQ를 멈출 때 cloudflared도 함께 멈춘다.

### 등록과 해제

사용자가 관리자 PowerShell에서 저장소 폴더로 가서 실행한다.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\services\install-services.ps1
```

[install-services.ps1](../../../deploy/services/install-services.ps1)은 다음을 한다.

1. 관리자 권한, 두 실행 파일과 설정 파일, `config.yml`의 자격 증명 파일 경로(경로만 보고 파일은 열지 않는다), `ingress validate`를 확인한다.
2. `Get-Credential`로 계정과 비밀번호를 묻는다. 사용자 이름은 `<사용자>`가 미리 채워져 있고, 스크립트가 앞에 `.\`를 붙인다. 26-12-02에 자격 증명 창이 `.\<사용자>`를 받지 않아 사용자 이름만 넣었다. 비밀번호는 Windows 계정 비밀번호이며 Windows Hello PIN이 아니다. 비밀번호가 비었거나 로컬 계정 확인에서 틀리면 아무것도 바꾸지 않고 끝낸다.
3. WinSW를 새 빈 임시 폴더에 내려받아 해시를 대조하고 `service\filebrowser-service.exe`로 놓고, 저장소의 XML을 그 옆에 복사한다.
4. 계정에 "서비스로 로그온" 권한을 준다.
5. 두 서비스가 이미 있으면 멈추고 지운다. 지우기 전에 서비스의 실행 경로(`Win32_Service.PathName`)에 기대한 실행 파일(`service\filebrowser-service.exe`, `cloudflared.exe`)이 들어 있는지 보고, 아니면 같은 이름의 다른 서비스로 보고 손대지 않은 채 끝낸다. 그다음 두 서비스를 수동 시작으로 등록하고, 계정을 사용자의 것으로 바꾸고, 둘 다 성공한 뒤에 자동 시작으로 바꾼다. 이 중 하나라도 실패하면 등록한 서비스를 지우고 오류를 그대로 내며 끝난다. 임시 프로세스는 이때까지 그대로 돈다.
6. 같은 실행 파일로 손으로 띄운 임시 프로세스를 끝내고 두 서비스를 시작한다. `127.0.0.1:8090`이 90초 안에 열리는지, cloudflared 로그에 60초 안에 `Registered tunnel connection`이 찍히는지 확인하고, 서비스의 상태와 계정을 출력한다. 서비스가 시작하지 못해도(로그온 실패 1069는 비밀번호가 틀렸거나 바뀐 것이라고 함께 알린다) 상태 표와 확인 결과는 출력한다. 하나라도 실패하면 종료 코드 1로 끝난다. 이때는 서비스가 등록된 채 멈춰 있고 임시 프로세스는 이미 끝났으므로, 원인을 고치고 다시 실행하거나 "시험할 때 켜고 끄기"대로 손으로 띄운다.

다시 실행하면 저장소의 파일로 두 서비스를 새로 등록한다. XML이나 `$CfBinPath`를 고쳤을 때, Windows 비밀번호를 바꿨을 때(바꾼 뒤에는 서비스가 시작하지 못한다) 다시 실행한다. 로컬 계정 확인이 맞는 비밀번호를 거부하면 `-SkipCredentialCheck`를 붙인다.

해제:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\services\uninstall-services.ps1
```

[uninstall-services.ps1](../../../deploy/services/uninstall-services.ps1)은 cloudflared, FBQ 순서로 멈추고 서비스 등록만 지운다. 등록 스크립트와 같이 실행 경로가 기대한 실행 파일이 아니면 손대지 않고 끝낸다. 실행 파일, 설정, 데이터, 로그, WinSW 사본, "서비스로 로그온" 권한은 그대로 둔다.

### 다루기

서비스를 멈추고 띄우는 명령은 관리자 PowerShell에서 실행한다. 상태와 로그는 일반 PowerShell에서도 본다.

```powershell
Get-CimInstance Win32_Service -Filter "Name='FileBrowserQuantum' OR Name='Cloudflared'" | Select-Object Name, State, StartMode, StartName
Restart-Service FileBrowserQuantum
Restart-Service Cloudflared
Stop-Service Cloudflared, FileBrowserQuantum
Start-Service FileBrowserQuantum, Cloudflared
Get-Content C:\_Utility\filebrowser-quantum\logs\filebrowser-service.out.log -Tail 50
Get-Content C:\_Utility\cloudflared\logs\cloudflared.log -Tail 20 -Wait
```

- FBQ 설정을 바꿀 때: `Stop-Service FileBrowserQuantum`, `deploy\fbq\install.ps1`, `Start-Service FileBrowserQuantum`.
- cloudflared 버전을 올릴 때: `Stop-Service Cloudflared`, `deploy\cloudflared\install.ps1`의 버전과 해시를 바꿔 실행, `Start-Service Cloudflared`.
- 서비스가 시작하지 못하면 이벤트 뷰어의 "Windows 로그 → 시스템"에서 서비스 관리자(Service Control Manager)의 오류를 본다. 로그온 실패(1069)는 비밀번호가 틀렸거나 바뀐 것이다.

26-12-02에 확인한 것과 확인하지 못한 것: 스크립트 셋의 구문 검사(`[System.Management.Automation.Language.Parser]::ParseFile`)와 ASCII 검사를 통과했다. WinSW v2.12.0을 빈 임시 폴더에 내려받아 해시를 대조했고, 이 XML을 읽혀 `status`가 `NonExistent`를 답하는 것으로 XML을 읽을 수 있음을 확인했다. `LsaAddAccountRights` 선언은 컴파일되고, 관리자 권한 없이 부르면 "Access is denied"로 끝난다. 실행 경로 확인은 이 PC의 다른 서비스(`Spooler`)에 대해 거부하는 것을 확인했다. 서비스 등록과 시작, 실패했을 때 지우는 동작은 사용자의 비밀번호와 관리자 권한이 필요해 에이전트가 실행하지 않았다.

## 시험할 때 켜고 끄기

Windows 서비스로 등록하기 전의 시험용 절차다. 서비스로 등록한 뒤에는 `Stop-Service FileBrowserQuantum`으로 서비스를 멈춘 다음에만 쓴다. 같은 포트를 두 프로세스가 열 수 없다.

앞에서 켜기(끌 때는 Ctrl+C):

```powershell
& 'C:\_Utility\filebrowser-quantum\filebrowser.exe' -c 'C:\_Utility\filebrowser-quantum\config.yaml'
```

뒤에서 켜기:

```powershell
$p = Start-Process -FilePath 'C:\_Utility\filebrowser-quantum\filebrowser.exe' `
  -ArgumentList '-c','C:\_Utility\filebrowser-quantum\config.yaml' `
  -WorkingDirectory 'C:\_Utility\filebrowser-quantum' -WindowStyle Hidden -PassThru
```

끄기와 꺼졌는지 확인:

```powershell
Get-Process -Name filebrowser -ErrorAction SilentlyContinue |
  Where-Object Path -eq 'C:\_Utility\filebrowser-quantum\filebrowser.exe' | Stop-Process
Get-NetTCPConnection -LocalPort 8090 -State Listen -ErrorAction SilentlyContinue   # 아무것도 나오지 않아야 한다
```

- 켜진 뒤 `Running at : http://127.0.0.1:8090/`이 찍히기까지 이 PC에서 약 25초 걸렸다.
- 브라우저로 `http://127.0.0.1:8090/`을 바로 열면 헤더가 없어 로그인되지 않는다. 화면으로 시험하려면 헤더를 넣어 주는 브라우저 확장이 필요하거나, Cloudflare를 연결한 뒤에 한다. 이번에는 화면을 시험하지 않았다.
- Git Bash의 curl로 API를 부를 때는 `MSYS_NO_PATHCONV=1`을 둔다. 없으면 `path=/`가 `C:\Program Files\Git`으로 바뀌어 요청이 깨진다.

## 시험용 폴더

`C:\_Utility\filebrowser-quantum\sandbox\`에 시험용 예시 파일을 손으로 만들어 두었다. 저장소에는 넣지 않는다.

| 경로 | 용도 |
| --- | --- |
| `README.md`, `edit-me.md`, `notes.txt` | 마크다운·텍스트 보기와 편집 |
| `src\Hello.java`, `src\app.ts` | 코드 보기 |
| `image.png`, `doc.pdf` | 이미지·PDF 보기 |
| `.env`, `.env.local`, `nested\level1\.env.production` | 숨김(`fileStartsWith`) 확인. 값은 가짜다 |
| `.git\config`, `.git\HEAD` | 숨김(`folderName`) 확인 |
| `nested\worktree\.git`(파일), `nested\worktree\.gitignore` | 워크트리식 `.git` 파일은 숨기고 `.gitignore`는 보이는지 확인 |
| `application.properties`, `nested\level1\db.properties` | 숨김(`fileEndsWith`) 확인 |
| `nested\level1\sub.env.example` | `.env`가 이름 가운데에 있으면 보이는지 확인 |
| `nested\level1\level2\deep.txt` | 중첩 폴더 |
| `big\big-150mb.bin` | 조각 업로드 시험용 150MB(157,286,400바이트) 난수 파일 |

시험 뒤에 시험 중 만든 파일을 지우고 `edit-me.md`를 원래 내용으로 돌렸다. 시험 중에 만들어진 사용자가 남지 않도록 `data\`의 DB와 `cache\`도 비웠다. 다음에 켜면 DB를 새로 만든다.

## 확인한 것 (26-11-28)

FBQ를 뒤에서 켜고 curl로 헤더를 직접 넣어 확인했다. 헤더 값은 가짜 주소 `tester@example.com`을 썼다. API 경로와 매개변수는 소스 `backend/internal/web/httpRouter.go`와 각 핸들러의 주석에서 확인했다. 아래 명령의 `$H`는 `Cf-Access-Authenticated-User-Email: tester@example.com`, `$B`는 `http://127.0.0.1:8090/api`다.

| 확인 | 명령 | 결과 |
| --- | --- | --- |
| `127.0.0.1`에서만 듣는다 | `Get-NetTCPConnection -State Listen -OwningProcess <PID>` | `127.0.0.1:8090` 하나 |
| 다른 주소로는 닿지 않는다 | 이 PC의 LAN IPv4, Tailscale IPv4, `[::1]`로 `curl http://<주소>:8090/` | 모두 연결 실패. `127.0.0.1`은 200 |
| 헤더 없는 요청은 거부 | `curl "$B/resources?source=sandbox&path=%2F"` | 401 |
| 헤더 값이 빈 요청은 거부 | `curl -H 'Cf-Access-Authenticated-User-Email;' ...` | 401 |
| 비밀번호 로그인 없음 | `curl -X POST "$B/auth/login?username=admin" -H 'X-Password: admin'`, 첫 화면 HTML의 설정 값 | 401. `passwordAvailable:false`, `proxyAvailable:true`. 시작 로그 `Auth Methods : [proxy]` |
| 헤더가 있으면 목록이 보인다 | `curl -H "$H" "$B/resources?source=sandbox&path=%2F"` | 200. 폴더 `big`, `nested`, `src`, 파일 `README.md`, `doc.pdf`, `edit-me.md`, `image.png`, `notes.txt` |
| 목록에서 숨김 | 위와 같이 `/`, `/nested/level1/`, `/nested/worktree/`를 본다 | `.env`, `.env.local`, `.env.production`, `.git` 폴더, `.git` 파일, `*.properties`가 없다. `sub.env.example`, `.gitignore`, `keep.txt`는 보인다 |
| 숨긴 폴더 목록 | `curl -H "$H" "$B/resources?source=sandbox&path=%2F.git%2F"` | 500(보이지 않는 경로로 거부) |
| 검색에서 숨김 | `curl -H "$H" "$B/tools/search?query=<낱말>&sources=sandbox"`, 낱말 `env`, `properties`, `git`, `config`, `HEAD`, `local`, `production` | `env`는 `nested/level1/sub.env.example`만, 나머지는 결과 없음. 대조로 `notes`는 `notes.txt`가 나온다 |
| 새로 만든 파일도 숨김 | `/newdir/`에 `.env.new`, `new.properties`, `.git/`, `visible.txt`를 올리고 목록과 검색을 본다 | 목록에는 `visible.txt`만 있다. 디스크에는 넷 다 있다 |
| 숨긴 파일을 정확한 경로로 받기 | `curl -H "$H" "$B/resources/download?source=sandbox&file=%2F.env"`, `"$B/raw?..."` | **받힌다(200, 내용이 그대로 온다).** `.env*`, `.git/config`, `.git/HEAD`, 워크트리 `.git`, `*.properties` 모두 같다. 요구사항이 받아들인 위험이다 |
| 숨긴 파일의 정보·내용 조회 | `curl -H "$H" "$B/resources?source=sandbox&path=%2F.env&content=true"` | 500(거부). 화면의 미리보기와 편집기로는 열리지 않을 것으로 본다(화면은 시험하지 않았다) |
| 폴더 zip에 숨긴 파일이 들어가는가 | `curl -H "$H" "$B/resources/download?source=sandbox&file=%2Fnested"` 후 zip 목록 | **들어간다.** `nested/level1/.env.production`, `nested/level1/db.properties`, `nested/worktree/.git`이 zip 안에 있다 |
| 삭제 거부 | `curl -X DELETE -H "$H" "$B/resources?source=sandbox&path=%2Fnotes.txt"`, 폴더 `/newdir/`, 업로드한 파일, `DELETE $B/resources/bulk` | 403, 403, 403, 207(`user is not allowed to delete`). 파일은 그대로 있다 |
| 새 폴더 | `curl -X POST -H "$H" "$B/resources?source=sandbox&path=%2Fnewdir%2F&isDir=true"` | 200, 디스크에 생긴다 |
| 업로드 | `curl -X POST -H "$H" --data-binary '...' "$B/resources?source=sandbox&path=%2Fnewdir%2Fup.txt"` | 200, 내용이 맞다 |
| 같은 이름 업로드 | 위를 다시, 그다음 `&override=true`를 붙여 | 409, 그다음 200으로 덮어쓴다 |
| 이름 바꾸기 | `curl -X PATCH -H "$H" "$B/resources" --data '{"action":"rename","items":[{"fromSource":"sandbox","fromPath":"/newdir/up.txt","toSource":"sandbox","toPath":"/newdir/renamed.txt"}]}'` | 200 |
| 이동 | 같은 형식으로 `"action":"move"`, `/src/renamed.txt`로 | 200 |
| 편집 저장 | `curl -X PUT -H "$H" --data-binary '...' "$B/resources?source=sandbox&path=%2Fedit-me.md"` | 200, 디스크의 내용이 바뀐다 |
| 공유 링크 거부 | `curl -X POST -H "$H" "$B/share" ...`, `curl -H "$H" "$B/share/list"` | 403, 403 |
| 만들어진 사용자의 권한 | `curl -H "$H" "$B/users?username=self"` | `loginMethod: proxy`, `admin/api/share: false`, 소스 권한 `view/download/modify/create: true`, `delete: false`, `uploadChunkSizeMb: 10` |
| 150MB 조각 업로드 | 10MB씩 15번 `curl -X POST` 헤더 `X-File-Chunk-Offset`, `X-File-Total-Size`, `X-File-Upload-Session`(웹 화면이 보내는 것과 같은 방식, 소스 `resource.go`) | 15번 모두 200, 마지막 응답 `complete:true`. 올라간 파일의 SHA-256이 원본과 같다 |
| 끈 뒤 | `Get-NetTCPConnection -LocalPort 8090 -State Listen`, `Get-Process filebrowser` | 듣는 것 없음, 프로세스 없음 |

### 확인하며 알게 된 것

- 숨김 규칙은 목록, 검색, 색인, 정보 조회에서만 막는다. 정확한 경로를 알면 `/api/resources/download`와 `/api/raw`로 받을 수 있고, 숨긴 파일이 든 폴더를 zip으로 받으면 zip 안에 들어간다. 앞의 것은 요구사항이 받아들인 위험이다. 뒤의 것(폴더 zip)은 요구사항이 다루지 않았다.
- FBQ는 헤더로 처음 확인한 사용자에게 세션 쿠키(유효 기간 2시간+30분, `auth.tokenExpirationHours` 기본값 2)를 준다. 그 쿠키만 있으면 헤더 없이도 요청이 통과한다. Cloudflare를 거치는 요청은 Access가 먼저 막으므로, 이 점이 문제가 되는 것은 같은 PC에서 오는 요청뿐이다. 같은 PC의 위험은 요구사항이 받아들였다.
- Access가 헤더에 다른 이메일을 넣으면 FBQ는 그 이메일로 사용자를 새로 만든다. 누구를 들여보낼지는 Access의 허용 이메일 하나에 달려 있다.

## 확인한 것 (26-12-02, Cloudflare 연결 뒤)

FBQ와 cloudflared를 손으로 띄운 임시 프로세스로 돌린 상태에서 밖에서 `https://files.spiaminto.com`을 열어 확인했다. 서비스로 등록한 뒤에 다시 확인하지는 않았다.

| 확인 | 결과 |
| --- | --- |
| Access 로그인 | 로그인하지 않은 브라우저는 Access의 Google 로그인으로 넘어가고, 허용한 이메일로 로그인하면 FBQ 화면이 열린다 |
| 캐시 | 응답의 `cf-cache-status`가 `DYNAMIC`이다. 캐시 우회 규칙이 걸려 Cloudflare가 저장하지 않는다 |
| 100MB를 넘는 업로드 | 브라우저 화면으로 150MB 파일을 올리면 끝까지 올라간다. FBQ가 10MB 조각으로 나눠 보내므로 요청 하나는 100MB 한도에 닿지 않는다 |
| cloudflared 연결 | 로그에 `Registered tunnel connection`이 네 번 찍힌다(연결 4개) |

### 확인하며 알게 된 것

- 브라우저의 개발자 도구에서 업로드할 때 `GET /api/quotas?source=sandbox`(하위 폴더에 올리면 `&path=...`가 붙는다)가 빨갛게 실패한다. 동작에는 문제가 없다.
  - 원인: 화면이 업로드 전에 폴더 용량 한도(quota)를 넘는지 미리 묻는다(소스 `frontend/src/utils/uploadQuota.js`의 `fetchFolderQuotaSnapshot`). 그런데 이 API는 관리자만 부를 수 있다(소스 `backend/internal/web/httpRouter.go`의 `withAdmin(quotasGetHandler)`, `middleware.go`의 `withAdminHelper`가 관리자가 아니면 403). 프록시 인증으로 만들어진 사용자는 관리자가 아니므로 403을 받는다.
  - 화면은 이 오류를 삼키고 "한도 없음"으로 보아 업로드를 그대로 진행한다(`catch`에서 `null`을 돌려준다). 알림도 띄우지 않는다. 용량 한도를 쓰지 않으므로 잃는 것이 없다.
  - 설정으로 고치지 않았다. 없애려면 사용자를 관리자로 올려야 하는데, 그러면 화면에서 설정과 권한을 바꿀 수 있게 되어 삭제 금지가 무의미해진다.
  - 소스로만 확인했다. curl로 재현하면 시험용 사용자가 DB에 생기므로 재현하지 않았다.

## 확인한 것 (26-12-02, 서비스 등록 뒤)

| 확인 | 결과 |
| --- | --- |
| 등록 스크립트 | 사용자가 관리자 PowerShell에서 실행했다. 비밀번호 확인, WinSW 해시 대조, "서비스로 로그온" 권한, 두 서비스 등록과 계정 변경, 자동 시작 전환, 임시 프로세스 정리가 차례로 끝났다 |
| 서비스 상태 | `FileBrowserQuantum`, `Cloudflared` 모두 `Running`, `Auto`, 계정 `.\<사용자>` |
| FBQ | `127.0.0.1:8090`이 열려 있다 |
| cloudflared | 서비스의 로그(`logs\cloudflared.log`)에 서울 접속점으로 `Registered tunnel connection`이 네 번 찍힌다 |
| 밖에서 | `https://files.spiaminto.com`이 Access 로그인으로 넘어간다(302) |

## 루트 바꾸기 (26-12-02)

사용자가 루트를 `C:\_workspace`로 바꾸고 `E:\workspace`를 더하기로 정했다. FBQ는 `server.sources`에 여러 소스를 둘 수 있어 설정만 바꾸면 된다. 화면에서는 소스마다 따로 고른다.

- 소스 이름은 `C-workspace`, `E-workspace`다. 두 소스의 `config`(공유 금지, 기본 권한, 숨김 규칙)는 같다.
- 이미 만들어진 사용자의 권한은 설정을 바꿔도 따라오지 않는다(설정 파일의 주석). 그래서 적용할 때 DB를 지워, 다음 로그인에서 사용자를 새 소스 둘의 권한으로 다시 만든다. DB에는 프록시 인증으로 만들어진 사용자 하나와 세션 서명 키만 있다. 세션이 끊겨도 Access를 통과한 요청이 헤더로 다시 로그인한다.

적용(관리자 PowerShell, 저장소 폴더에서):

```powershell
Stop-Service FileBrowserQuantum
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\fbq\install.ps1
Remove-Item C:\_Utility\filebrowser-quantum\data\filebrowser.sqlite
Start-Service FileBrowserQuantum
```

26-12-02에 확인한 것: 바꾼 설정의 사본을 포트 8091, 임시 DB와 캐시로 고쳐 따로 띄웠다. 시작 로그에 `Sources : [C-workspace: C:\_workspace E-workspace: E:\workspace]`가 찍히고 두 소스의 색인을 시작했다. 헤더로 만든 시험용 사용자는 두 소스 모두 `delete: false`인 권한을 받았고, 두 소스의 최상위 목록이 200으로 나왔다. 확인한 뒤 사본과 임시 파일을 지웠다.

26-12-02에 사용자가 위의 적용 명령을 실행한 뒤 확인한 것:

- 서비스의 설정에 두 소스가 들어갔고 DB가 새로 만들어졌다. 서비스 로그에서 `C-workspace`의 목록과 미리보기 요청이 200으로 처리된다.
- 사용자가 화면에서 확인했다. 사이드바에 `C-workspace`와 `E-workspace`가 보이고, 파일 메뉴에 삭제가 표시되지 않는다. FBQ는 권한이 없는 동작을 메뉴에서 빼고, API로 보내도 거부한다(`delete: false`).

## 남은 일

- 재부팅해 로그인 전에 두 서비스가 뜨고 밖에서 열리는지 확인한다.
