# Claude Desktop MCP Tool (Windows)

Antigravity / Cursor 등 MCP 지원 IDE에서 Claude 데스크톱 앱을 제어하는 MCP 서버입니다.  
Windows UI Automation + PowerShell을 사용하여 Claude 데스크톱 앱에 프롬프트를 전송하고 응답을 받아옵니다.

## Features / 기능

- IDE에서 Claude 데스크톱 앱에 직접 질문 전송
- Claude 대화 목록 조회
- 한국어/중국어 등 유니코드 문자 완벽 지원 (Base64 인코딩)
- ChatGPT MCP와 함께 사용하면 Gemini + ChatGPT + Claude 3개 AI 동시 활용 가능

## 사전 요구사항

- **Windows 10/11**
- [Claude 데스크톱 앱](https://claude.ai/download) 설치 완료
- [Node.js](https://nodejs.org/) 18 이상

## 설치

1. 프로젝트 폴더에서:

```bash
npm install
npm run build
```

2. Antigravity `mcp_config.json` 설정:

```json
{
  "mcpServers": {
    "claude-desktop-mcp": {
      "command": "node",
      "args": [
        "C:\\경로\\claude-desktop-mcp-windows\\dist\\index.js"
      ],
      "env": {
        "NODE_ENV": "production"
      }
    }
  }
}
```

3. IDE 재시작

## 사용법

- "Claude에게 이 코드 리뷰해달라고 해"
- "Claude 대화 목록 보여줘"
- "Claude에게 양자컴퓨팅에 대해 설명해달라고 해"

## ChatGPT MCP와 함께 사용

두 MCP를 동시에 등록하면 Gemini가 ChatGPT와 Claude 모두에게 질문할 수 있습니다:

```json
{
  "mcpServers": {
    "chatgpt-mcp": {
      "command": "node",
      "args": ["C:\\경로\\claude-chatgpt-mcp-windows\\dist\\index.js"],
      "env": { "NODE_ENV": "production" }
    },
    "claude-desktop-mcp": {
      "command": "node",
      "args": ["C:\\경로\\claude-desktop-mcp-windows\\dist\\index.js"],
      "env": { "NODE_ENV": "production" }
    }
  }
}
```

## 동작 원리

```
Antigravity (Gemini) → MCP Server (Node.js)
                            ↓
                     PowerShell 스크립트 실행
                            ↓
                  Windows UI Automation API
                            ↓
                    Claude 데스크톱 앱 제어
```

## 프로젝트 구조

```
claude-desktop-mcp-windows/
├── index.ts                           # 메인 MCP 서버
├── scripts/
│   ├── check-claude.ps1              # Claude 설치/실행 확인
│   ├── ask-claude.ps1                # 프롬프트 전송 & 응답 수신
│   └── get-conversations-claude.ps1  # 대화 목록 조회
├── package.json
├── tsconfig.json
└── README.md
```

## License

MIT
