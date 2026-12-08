# ModelHub – Free AI Model Directory (iOS / iPadOS)

A SwiftUI app that pulls **live model lists** from **OpenRouter** and **Groq**, shows which
ones are free, tags each as **Text / Image Gen / Vision / Audio / Code**, ranks them, and lets
you try them in a unified Workspace (chat, code, image generation and text files).

## Features
- Live free-model lists from OpenRouter (`/api/v1/models`) and Groq (`/openai/v1/models`)
- Capability badges: Text, Image Gen, Vision, Audio, Code
- Ranking (overall + per capability)
- Search, provider filter, capability filter, free-only toggle, sorting
- Model details with copyable model ID, cURL / Python snippets, JSON config export
- Workspace: choose Chat, Code, Image or Files in one tab; search compatible free models, keep separate in-memory threads and drafts, edit/import/export UTF-8 source files, and generate or review code. Code is not executed locally. Image generation requires a compatible free OpenRouter model.
- API keys stored in the iOS Keychain
- iPad sidebar layout (NavigationSplitView), collapses on iPhone

## Z.ai / GLM provider

The third provider uses the standard OpenAI-compatible Z.ai endpoint (`https://api.z.ai/api/paas/v4`). The curated catalogue includes GLM-4.7-Flash, GLM-4.5-Flash and GLM-4.6V-Flash, listed free in the official pricing documentation. This is not a live model-discovery endpoint: model availability and pricing can change. The app does not automatically fall back to paid GLM models. Vision is a model capability; the current workspace sends text prompts only. Add a standard Z.ai key in Settings. See https://docs.z.ai/guides/overview/pricing.

## Run it
Requires Xcode 15+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
xcodegen generate
open ModelHub.xcodeproj
```
Pick a simulator or your device, set your Team under *Signing & Capabilities*, and run.

(No XcodeGen? Create a new iOS App project named ModelHub in Xcode, delete the template
files, and drag the `ModelHub/` folder in.)

## API keys
Open **Settings** in the app:
- OpenRouter: https://openrouter.ai/keys (the model list loads without a key; chatting needs one)
- Groq: https://console.groq.com/keys (needed for the model list and chatting)

Never commit keys to the repo. They live only in the device Keychain.

## About the ranking
There is no official "best model" API, so scores (0–10) are a transparent heuristic in
`Models/Ranker.swift`: parameter count parsed from the model ID, context window, recency,
and number of capabilities. Tweak the weights to taste.

## Project layout
```
ModelHub/
  ModelHubApp.swift
  Models/      AIModel, Provider, Capability, Ranker
  Services/    OpenRouterService, GroqService, ChatService, KeychainStore
  ViewModels/  ModelStore
  Views/       Root, Home, ModelList, ModelDetail, Rankings, UnifiedWorkspace, Settings, Components
  Utilities/   Theme, SnippetBuilder
```

## CI
`.github/workflows/build.yml` generates the project and builds for the simulator on every push.

## Workspace

The Workspace uses free models only. Each mode keeps its own model selection, conversation and prompt draft while the app is open. Code and Files share an editable document. AI-generated replacement code is applied only when you choose Apply. Imported text and code are sent to the selected provider only when you submit a request. Conversations are held in memory, not saved across app restarts. API keys remain in Keychain.

## Background responses

While an AI request is running, ModelHub asks UIKit for a finite background execution window. You can switch apps or lock the screen; completed replies remain in the current workspace session and a green check indicates a reply completed while inactive. If iOS expires the window, the request is cancelled and the original prompt is restored when possible. Background time is determined by iOS; this does not guarantee long-running completion, survive force-quitting, or run continuously. No audio or location background modes are used.
