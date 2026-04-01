# Product Requirements Document (PRD)

## Flowpoke - A Gentle Poke to Keep You in Flow

**Version**: 1.0
**Last Updated**: December 8, 2024
**Author**: FlowPoke Team
**Status**: Design Complete, Ready for Development
**Name Origin**: Like Slowpoke, but for productivity - gentle, not rushed

---

## 1. Executive Summary

### 1.1 Product Vision

A beautiful, ambient macOS desktop companion that keeps you focused, tracks your time, and gently nudges you back when you stray. Think "Granola for your whole workday" - not just meetings.

### 1.2 Problem Statement

Existing productivity apps are either:
- Too corporate/clinical (Rize, RescueTime)
- Missing AI chat capabilities for querying your data
- Subscription-based ($15+/month)
- Lacking aesthetic customization
- Blocking-focused rather than awareness-focused

### 1.3 Solution

A free, local, beautiful focus companion that:
- Tracks time automatically without friction
- Provides gentle, non-intrusive nudges
- Lets you chat with your productivity data
- Syncs with your calendar for context-aware focus
- Offers multiple aesthetic themes (including purple!)

### 1.4 Success Metrics

- Daily active usage
- Reduction in time spent on distraction apps during focus sessions
- User satisfaction with chat query accuracy
- Theme customization engagement

---

## 2. Target User

### 2.1 Primary Persona

**Name**: Alex (composite persona)
**Role**: Knowledge worker, creative, easily distracted
**Pain Points**:
- Gets lost in Discord, Kindle, personal browsing during work
- Wants accountability without harsh blocking
- Cares about aesthetics and mood
- Wants to understand where time goes
- Uses Google Calendar for time blocking

### 2.2 User Needs

| Need | Priority | Solution |
|------|----------|----------|
| Know where time goes | High | Automatic app/window tracking |
| Stay on task | High | Focus sessions with allowed apps |
| Gentle reminders | High | Non-audio notifications/nudges |
| Query past activity | Medium | Chat interface with OpenRouter |
| Calendar integration | Medium | Google Calendar sync |
| Aesthetic customization | Medium | Theme system |
| Day summaries | Medium | AI-generated summaries |

---

## 3. Features & Requirements

### 3.1 Core Features

#### 3.1.1 App Monitoring

**Description**: Automatically track which applications and windows are active.

**Requirements**:
- [ ] Track active application name
- [ ] Track window title (for context like which browser tab)
- [ ] Log timestamps for app switches
- [ ] Store in local SQLite database
- [ ] Categorize apps (work, personal, communication, etc.)
- [ ] Respect privacy - all data stays local

**Technical Notes**:
- Use macOS Accessibility APIs
- Requires user permission grant
- Sample every 1-5 seconds (configurable)

#### 3.1.2 Focus Sessions

**Description**: Define focused work periods with allowed apps.

**Requirements**:
- [ ] Start session with task description ("Working on API design")
- [ ] Define allowed apps for session (VSCode, Terminal, Figma)
- [ ] Set session duration (pomodoro-style or custom)
- [ ] Pause/resume sessions
- [ ] End session manually or automatically
- [ ] Track session history

**User Flow**:
1. Click menu bar icon → "Start Focus"
2. Enter task name
3. Select allowed apps (or use preset)
4. Set duration (optional)
5. Begin session

#### 3.1.3 Distraction Alerts

**Description**: Notify user when using non-allowed apps during focus.

**Requirements**:
- [ ] Detect when active app is not in allowed list
- [ ] Wait configurable grace period (default: 30 seconds)
- [ ] Show notification with context ("Hey, you've been on Discord for 2 minutes...")
- [ ] Two alert styles (user configurable per session):
  - Gentle macOS notification
  - Floating nudge near cursor
- [ ] No audio by default (optional enable)
- [ ] "Snooze" option (5 min)
- [ ] "Add to allowed" option
- [ ] "End session" option

**Alert Content Examples**:
- "Hey, you've been on Discord for 2m 34s. Wasn't this a coding block?"
- "Kindle detected during 'API Design' focus. Need a break?"
- "That's 5 minutes on Twitter. Ready to get back to it?"

#### 3.1.4 Time Tracking Database

**Description**: Store all activity data locally.

**Schema**:
```sql
-- App activity log
CREATE TABLE activity (
    id INTEGER PRIMARY KEY,
    timestamp DATETIME,
    app_name TEXT,
    window_title TEXT,
    duration_seconds INTEGER,
    category TEXT,
    session_id INTEGER NULL
);

-- Focus sessions
CREATE TABLE sessions (
    id INTEGER PRIMARY KEY,
    task_name TEXT,
    start_time DATETIME,
    end_time DATETIME NULL,
    allowed_apps TEXT, -- JSON array
    status TEXT -- active, completed, cancelled
);

-- App categories
CREATE TABLE categories (
    app_name TEXT PRIMARY KEY,
    category TEXT -- work, personal, communication, entertainment, etc.
);

-- Daily summaries (cached)
CREATE TABLE daily_summaries (
    date DATE PRIMARY KEY,
    summary_json TEXT,
    generated_at DATETIME
);
```

#### 3.1.5 Google Calendar Integration

**Description**: Sync with calendar for context-aware focus.

**Requirements**:
- [ ] OAuth2 authentication with Google
- [ ] Pull today's events
- [ ] Display current/upcoming event in widget
- [ ] Auto-start focus sessions from calendar blocks (optional)
- [ ] Show "Next: Meeting with Sarah in 15min"
- [ ] Detect meeting conflicts with focus sessions

**User Flow**:
1. Settings → Connect Google Calendar
2. OAuth flow in browser
3. Store refresh token securely in Keychain
4. Sync events daily + on-demand

#### 3.1.6 Chat Interface (OpenRouter)

**Description**: Query your productivity data conversationally.

**Requirements**:
- [ ] Chat input in menu bar dropdown or floating widget
- [ ] Send queries to OpenRouter with context
- [ ] Support queries like:
  - "How much time did I spend on Discord today?"
  - "What distracted me most this morning?"
  - "Summarize my productivity today"
  - "What was I doing at 2pm?"
  - "Compare today to yesterday"
- [ ] Show response in chat bubble
- [ ] Maintain conversation history (per session)

**Technical Notes**:
- Use OpenRouter API (user has key)
- Send relevant data context with query
- Model: claude-3-haiku or similar (fast, cheap)
- Estimated cost: $0.01-0.05/day

**Prompt Template**:
```
You are a helpful productivity assistant analyzing the user's computer activity.

Today's date: {date}
Current time: {time}

Activity data:
{activity_summary}

Current focus session: {session_info}

Calendar events today:
{calendar_events}

User question: {query}

Provide a helpful, concise response. Be friendly but direct.
```

#### 3.1.7 Daily Summaries

**Description**: AI-generated end-of-day summary.

**Requirements**:
- [ ] Generate summary on demand ("Summarize my day")
- [ ] Optional: auto-generate at end of workday
- [ ] Include:
  - Total focus time
  - Top apps by time
  - Distraction patterns
  - Comparison to goals
  - Notable observations
- [ ] Cache summaries in database

---

### 3.2 User Interface

#### 3.2.1 Menu Bar Icon

**Requirements**:
- [ ] Minimal icon (changes based on state)
- [ ] States: idle, focus active, meeting, break
- [ ] Click to open dropdown

#### 3.2.2 Menu Bar Dropdown

**Contents**:
- Current status (focus session or idle)
- Quick stats (today's focus time, current streak)
- Chat input field
- Recent chat responses
- "Start Focus" button
- "View Stats" link
- "Settings" link

#### 3.2.3 Floating Widget

**Requirements**:
- [ ] Optional, user-toggleable
- [ ] Draggable to any screen position
- [ ] Shows:
  - Current task/meeting name
  - Timer (if focus session active)
  - Allowed apps (icons)
- [ ] Expandable for more details
- [ ] Theme-aware styling

#### 3.2.4 Settings Window

**Sections**:
- General (launch at login, default session duration)
- Appearance (theme selector, widget visibility)
- Focus (default allowed apps, alert style, grace period)
- Calendar (Google account connection)
- AI (OpenRouter API key)
- Data (export, clear history)

---

### 3.3 Theme System

#### 3.3.1 Requirements

- [ ] Theme selector in settings
- [ ] Theme affects all UI elements
- [ ] Smooth transitions between themes
- [ ] Persist theme preference

#### 3.3.2 Included Themes

| Theme | Primary | Secondary | Accent | Vibe |
|-------|---------|-----------|--------|------|
| **Violet Hour** | #6B46C1 | #553C9A | #9F7AEA | Purple gradient, soft glows |
| **Sparkle** | #F9A8D4 | #EC4899 | #FBBF24 | Stars, playful, light |
| **Glass** | rgba(255,255,255,0.1) | rgba(0,0,0,0.1) | #3B82F6 | Frosted, professional |
| **Midnight** | #1A1A2E | #16213E | #E94560 | Deep, neon accents |
| **Soft** | #FDF2F8 | #FCE7F3 | #EC4899 | Pastels, cozy |
| **Mono** | #FFFFFF | #000000 | #666666 | B&W, minimal |

#### 3.3.3 Theme Assets

Each theme includes:
- Color palette (primary, secondary, accent, text, background)
- Border radius values
- Shadow definitions
- Optional: particle effects (Sparkle theme)
- Optional: blur intensity (Glass theme)

---

## 4. Technical Architecture

### 4.1 Technology Stack

| Component | Technology | Reason |
|-----------|------------|--------|
| Language | Swift 5.9+ | Native macOS, modern |
| UI Framework | SwiftUI | Declarative, theme-friendly |
| Database | SQLite (via GRDB or SQLite.swift) | Local, lightweight |
| AI | OpenRouter API | User already has key |
| Calendar | Google Calendar API | Standard, free |
| Keychain | Security.framework | Secure token storage |

### 4.2 Project Structure

```
FocusApp/
├── FocusApp.xcodeproj
├── Sources/
│   ├── App/
│   │   ├── FocusApp.swift          # App entry point
│   │   ├── AppDelegate.swift       # Menu bar setup
│   │   └── AppState.swift          # Global state
│   ├── Views/
│   │   ├── MenuBarView.swift
│   │   ├── FloatingWidgetView.swift
│   │   ├── SettingsView.swift
│   │   ├── ChatView.swift
│   │   └── Components/
│   ├── Models/
│   │   ├── Activity.swift
│   │   ├── Session.swift
│   │   ├── CalendarEvent.swift
│   │   └── Theme.swift
│   ├── Services/
│   │   ├── ActivityMonitor.swift   # Accessibility API
│   │   ├── DatabaseService.swift   # SQLite
│   │   ├── CalendarService.swift   # Google Calendar
│   │   ├── OpenRouterService.swift # AI chat
│   │   └── NotificationService.swift
│   └── Themes/
│       ├── ThemeManager.swift
│       └── Themes/
│           ├── VioletHour.swift
│           ├── Sparkle.swift
│           └── ...
├── Resources/
│   ├── Assets.xcassets
│   └── Info.plist
└── Tests/
```

### 4.3 Permissions Required

| Permission | Purpose | When Requested |
|------------|---------|----------------|
| Accessibility | Monitor active app/window | First launch |
| Notifications | Send alerts | First focus session |
| Internet | OpenRouter API, Google Calendar | When features used |

### 4.4 Data Privacy

- All activity data stored locally only
- No telemetry or analytics
- API calls only for explicit features (chat, calendar)
- User controls all data (export, delete)

---

## 5. User Flows

### 5.1 First Launch

```
1. App launches
2. Welcome screen explains features
3. Request Accessibility permission
4. Optional: Connect Google Calendar
5. Optional: Enter OpenRouter API key
6. Choose default theme
7. App ready, menu bar icon appears
```

### 5.2 Start Focus Session

```
1. Click menu bar icon
2. Click "Start Focus"
3. Enter task name (or select from recent)
4. Select allowed apps (checkboxes, searchable)
5. Set duration (optional, presets available)
6. Click "Begin"
7. Widget appears (if enabled)
8. Timer starts, monitoring begins
```

### 5.3 Distraction Detected

```
1. User switches to non-allowed app
2. Grace period countdown (30s default)
3. If still on app after grace period:
   a. Notification appears with context
   b. Options: Back to Focus | Snooze 5m | Add to Allowed | End Session
4. User makes choice
5. Continue monitoring
```

### 5.4 Chat Query

```
1. Click menu bar icon
2. Type in chat field: "How long on Discord today?"
3. Loading indicator
4. Response appears: "You spent 47 minutes on Discord today..."
5. Chat history maintained for session
```

---

## 6. Competitive Analysis

| Feature | This App | Rize | RescueTime | Session |
|---------|----------|------|------------|---------|
| Auto time tracking | Yes | Yes | Yes | No |
| Focus sessions | Yes | Yes | Yes | Yes |
| App blocking | No (awareness only) | Yes | Yes | Yes |
| AI chat queries | Yes | Partial | No | No |
| Calendar integration | Yes | Yes | Yes | Partial |
| Theme customization | Yes (6 themes) | No | No | Limited |
| Price | Free | $15/mo | $12/mo | $5/mo |
| Local/private | Yes | Cloud | Cloud | Local |

**Differentiators**:
1. Conversational AI interface for querying data
2. Full theme customization (aesthetics matter)
3. Awareness-based, not blocking-based
4. Free, local, private

---

## 7. Development Phases

### Phase 1: Foundation (MVP)
- [ ] Xcode project setup
- [ ] Menu bar app skeleton
- [ ] Basic UI with one theme
- [ ] Accessibility permission handling
- [ ] App monitoring (active app name)
- [ ] SQLite database setup
- [ ] Simple activity logging

### Phase 2: Focus Sessions
- [ ] Focus session creation UI
- [ ] Allowed apps selection
- [ ] Session timer
- [ ] Floating widget (basic)
- [ ] Distraction detection
- [ ] Notification alerts

### Phase 3: Intelligence
- [ ] Window title tracking
- [ ] Google Calendar OAuth
- [ ] Calendar event display
- [ ] OpenRouter integration
- [ ] Chat interface
- [ ] Basic query handling

### Phase 4: Polish
- [ ] All 6 themes
- [ ] Theme transitions
- [ ] Daily summaries
- [ ] Stats dashboard
- [ ] Settings refinement
- [ ] Edge cases and bugs

### Phase 5: Launch
- [ ] App icon design
- [ ] Final testing
- [ ] Documentation
- [ ] Optional: Notarization for distribution

---

## 8. Open Questions

1. **Name**: Final decision between Glint, Flowpoke, Gentlepoke?
2. **Blocking**: Should we add optional hard blocking in future?
3. **Sync**: Any desire to sync data across devices later?
4. **Sharing**: Export/share daily summaries to Obsidian?

---

## 9. Appendix

### 9.1 Similar Apps Research

- [Rize](https://rize.io/) - $15/mo, automatic tracking, AI insights
- [RescueTime](https://www.rescuetime.com) - Focus time blocking, no chat
- [Session](https://www.stayinsession.com/) - Pomodoro + Slack integration
- [Timing](https://timingapp.com/) - Mac-native, automatic tracking
- [Flow](https://www.flow.app/) - Simple free pomodoro

### 9.2 Design Inspiration

- Granola (meeting notes) - conversational AI vibe
- Arc browser - aesthetic customization
- Raycast - menu bar interaction pattern
- Notion - clean, themeable UI

### 9.3 API References

- [OpenRouter API Docs](https://openrouter.ai/docs)
- [Google Calendar API](https://developers.google.com/calendar)
- [macOS Accessibility API](https://developer.apple.com/documentation/applicationservices/axuielement_h)
