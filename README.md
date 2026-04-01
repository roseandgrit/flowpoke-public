# Flowpoke

> A gentle poke to keep you in flow.

A beautiful, ambient desktop companion that keeps you focused, tracks your time, and gently nudges you back when you stray. Like Slowpoke, but for your productivity.

## Features

- **Activity Monitoring**: Tracks active app + window title every second
- **Focus Sessions**: Start timed sessions with allowed apps (presets: Deep Work, Writing, Design, Meetings, Research)
- **Distraction Detection**: Gentle nudges when you stray from allowed apps (configurable grace period)
- **AI Chat**: Ask questions about your day via OpenRouter ("How long was I on Discord?")
- **Google Calendar Sync**: Auto-detects meetings, 5-min warnings, pulls today's schedule
- **Theme System**: 6 themes including Violet Hour (purple default), Sparkle, Glass, Midnight, Soft, Mono
- **Local Database**: SQLite stores all activity data locally - no cloud, your data stays yours

## Screenshots

*Coming soon*

## Installation

### Requirements
- macOS 13.0+ (Ventura or later)
- Xcode 15+
- Google account (for Calendar integration)
- OpenRouter API key (for AI chat)

### Build from Source

1. Clone the repo:
   ```bash
   git clone https://github.com/YOUR-USERNAME/flowpoke.git
   cd flowpoke
   ```

2. Open in Xcode:
   - Open `FlowPoke.xcodeproj` (or create new macOS App project and add source files)
   - Set Team in Signing & Capabilities
   - Add "Accessibility" capability for app monitoring

3. Build and run (Cmd+R)

4. Grant permissions when prompted:
   - **Accessibility**: Required for tracking active apps
   - **Notifications**: For distraction alerts

### First Run Setup

1. Click the circle icon in your menu bar
2. Go to **Settings > Integrations**
3. Add your **OpenRouter API key** (get one at [openrouter.ai/keys](https://openrouter.ai/keys))
4. Click **Connect Google Calendar** to sync your schedule

## Usage

### Starting a Focus Session

1. Click the Flowpoke icon in menu bar
2. Click **Start Focus Session**
3. Choose a preset or enter custom task name
4. Select duration (or no limit)
5. Focus! Flowpoke will alert you if you stray to non-allowed apps

### Chat with Your Day

Type questions in the chat input:
- "How much time did I spend on Discord today?"
- "What distracted me most this morning?"
- "Summarize my productivity today"
- "Compare today to yesterday"

### Themes

Switch themes from the menu bar dropdown (click the emoji). Available themes:
- Violet Hour (purple gradient, default)
- Sparkle (playful pinks/yellows)
- Glass (frosted glassmorphism)
- Midnight (dark with neon accents)
- Soft (pastel lavender)
- Mono (minimal black/white)

## Architecture

```
Flowpoke/
├── Sources/
│   ├── App/
│   │   ├── FlowpokeApp.swift      # App entry point
│   │   ├── AppDelegate.swift       # Menu bar setup, monitoring
│   │   └── AppState.swift          # Global state management
│   ├── Models/
│   │   ├── Activity.swift          # Activity log model
│   │   ├── FocusSession.swift      # Focus session model
│   │   ├── CalendarEvent.swift     # Calendar event model
│   │   └── ChatMessage.swift       # Chat message model
│   ├── Services/
│   │   ├── ActivityMonitor.swift   # Accessibility API monitoring
│   │   ├── DatabaseService.swift   # SQLite operations
│   │   ├── GoogleCalendarService.swift # OAuth + Calendar API
│   │   ├── NotificationService.swift   # System notifications
│   │   └── OpenRouterService.swift     # AI chat API
│   ├── Views/
│   │   ├── MenuBarView.swift       # Main popover UI
│   │   ├── FloatingWidgetView.swift # Optional floating widget
│   │   └── SettingsView.swift      # Settings window
│   └── Themes/
│       └── Theme.swift             # Theme definitions
```

## Tech Stack

- **Language**: Swift + SwiftUI
- **Database**: SQLite (via sqlite3)
- **AI Backend**: OpenRouter API (Claude 3 Haiku)
- **Calendar**: Google Calendar API with OAuth 2.0
- **Monitoring**: macOS Accessibility APIs (AXUIElement)

## Privacy

- All activity data stored locally in `~/Library/Application Support/Flowpoke/`
- No telemetry, no analytics, no cloud sync
- Google Calendar uses OAuth (we don't store your Google password)
- OpenRouter API calls only when you use the chat feature

## Cost

| Component | Cost |
|-----------|------|
| App | Free |
| Activity monitoring | Free |
| SQLite database | Free |
| Google Calendar API | Free |
| OpenRouter API | ~$0.01-0.05/day |

**Total**: Essentially free (pennies/day for AI chat)

## Project Status

- [x] Project scaffolding
- [x] Core app structure
- [x] Menu bar + popover UI
- [x] App monitoring (Accessibility API)
- [x] SQLite database
- [x] Focus sessions with presets
- [x] Distraction detection + alerts
- [x] Google Calendar OAuth integration
- [x] Calendar event sync + meeting detection
- [x] OpenRouter chat integration
- [x] Theme system (6 themes)
- [x] Settings window
- [ ] Floating widget polish
- [ ] App icon in menu bar states
- [ ] Export data feature
- [ ] Break reminders

## Docs

- [PRD.md](./PRD.md) - Full Product Requirements Document
- [.claude/CLAUDE.md](./.claude/CLAUDE.md) - Context for Claude Code
- [docs/rive-setup.md](./docs/rive-setup.md) - Rive mascot setup, export names, and rebuild workflow

## Contributing

This is a personal project, but feel free to fork and make it your own!

## License

MIT

---

Built with love and purple gradients.
