# Jariyah Now Mobile

Native Android-first Expo app for turning Quran verses into shareable reels.

## Run

```bash
cp .env.example .env
npm install
npx expo start --android
```

## Build an APK

```bash
npm install -g eas-cli
eas login
eas build --platform android --profile preview
```

## Architecture

- React Native + Expo + TypeScript
- Zustand builder state
- TanStack Query for Quran data
- AlQuran Cloud for Arabic text, Pickthall translation, and reciter audio
- Existing Jariyah Now Next.js API for render jobs

## Important backend gap

The current web repository creates render jobs but completes video rendering in the browser. Android expects `/api/render` to run a server-side Remotion worker and `/api/render-status` to return a final MP4 URL. Until that worker is deployed, native creation and preview work, but final MP4 export will remain in the rendering state.
