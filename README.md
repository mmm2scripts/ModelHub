# ModelHub – Free AI Model Directory (iOS / iPadOS)

A SwiftUI app that pulls **live model lists** from **OpenRouter** and **Groq**, shows which
ones are free, tags each as **Text / Image Gen / Vision / Audio / Code**, ranks them, and lets
you try them in a built-in Playground (text chat + image generation).

## Features
- Live free-model lists from OpenRouter (`/api/v1/models`) and Groq (`/openai/v1/models`)
- Capability badges: Text, Image Gen, Vision, Audio, Code
- Ranking (overall + per capability)
- Search, provider filter, capability filter, free-only toggle, sorting
- Model details with copyable model ID, cURL / Python snippets, JSON config export
- Playground: chat with any model, generate images with image-capable OpenRouter models
- API keys stored in the iOS Keychain
- iPad sidebar layout (NavigationSplitView), collapses on iPhone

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
  Views/       Root, Home, ModelList, ModelDetail, Rankings, Playground, Settings, Components
  Utilities/   Theme, SnippetBuilder
```

## CI
`.github/workflows/build.yml` generates the project and builds for the simulator on every push.
