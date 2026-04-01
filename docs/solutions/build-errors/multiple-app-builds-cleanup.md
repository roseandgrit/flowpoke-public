---
title: Multiple FlowPoke.app Builds in Spotlight - Cleaning Up Build Artifacts
category: build-errors
problem_type: build-environment-issue
severity: moderate
date: 2025-12-31
components:
  - Xcode Build System
  - macOS Applications
  - DerivedData
tags:
  - build-cleanup
  - xcode-cache
  - derived-data
  - app-bundling
  - spotlight
symptoms:
  - Multiple versions of FlowPoke.app appeared in Spotlight search
  - User couldn't tell which build to launch
  - Confusion between debug and release builds
  - Old cached builds from previous sessions still present
resolution_status: resolved
---

## Problem

When searching for FlowPoke in Spotlight, multiple app entries appeared, creating confusion about which version to launch. This happened because:

1. **DerivedData contains app bundles**: Xcode stores built app bundles in `~/Library/Developer/Xcode/DerivedData/`
2. **Spotlight indexes DerivedData**: macOS Spotlight automatically indexes the entire DerivedData directory
3. **Multiple build configurations accumulate**: Debug builds, scheme variations, and old builds all create separate app bundles
4. **Installation adds to /Applications**: The app in /Applications is also indexed by Spotlight

This created confusion during development because:
- Running from Xcode builds to DerivedData
- Old builds from previous sessions lingered
- User couldn't visually distinguish debug vs release in Spotlight

## Solution

Implemented a complete build cleanup strategy:

### Step 1: Clean DerivedData

```bash
# Remove FlowPoke-specific DerivedData
rm -rf ~/Library/Developer/Xcode/DerivedData/FlowPoke*

# Or clean ALL Xcode cache (aggressive)
rm -rf ~/Library/Developer/Xcode/DerivedData/*
```

### Step 2: Remove Old App Bundles

```bash
# Remove any old FlowPoke builds from /Applications
rm -rf /Applications/FlowPoke.app

# Or move to Trash instead of deleting
mv /Applications/FlowPoke.app ~/.Trash/
```

### Step 3: Clear Spotlight Cache

```bash
# Force Spotlight to reindex
killall -KILL mds
# Wait a few seconds, then Spotlight will rebuild its index

# Or exclude DerivedData from Spotlight entirely:
# System Settings > Siri & Spotlight > Exclude Folders
# (Add ~/Library/Developer/Xcode/DerivedData)
```

### Step 4: Rebuild and Verify

```bash
# In Xcode
- Product > Clean Build Folder (Shift+Cmd+K)
- Product > Build (Cmd+B)
- Product > Run (Cmd+R)
```

After cleanup, Spotlight should only show one FlowPoke.app (the one in /Applications, if installed).

## Prevention

### Development Workflow

1. **Always run from Xcode during development** rather than launching from /Applications
   - This ensures you're testing the current code
   - Avoids confusion about which build is running

2. **Periodically clean DerivedData** (weekly or when switching between major branches)
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData/FlowPoke*
   ```

3. **Keep only one release build in /Applications**
   - Delete old releases after installing new ones
   - Or don't keep the app in /Applications during active development

4. **Exclude DerivedData from Spotlight** to prevent it from appearing in searches

### Automation

Create a cleanup script in the project:

```bash
#!/bin/bash
# scripts/clean-build-cache.sh

echo "Cleaning Xcode build cache..."
rm -rf ~/Library/Developer/Xcode/DerivedData/FlowPoke*

echo "Removing old app bundles..."
rm -rf /Applications/FlowPoke.app

echo "Done. Rebuild in Xcode to get fresh cache."
```

Then call from package root:
```bash
./scripts/clean-build-cache.sh
```

## Root Cause Analysis

This is a common macOS/Xcode issue that occurs because:

1. **Spotlight is overly aggressive**: It indexes everything including build artifacts
2. **Xcode's build system creates multiple products**: Each scheme, configuration, and build creates separate bundles
3. **No automatic cleanup**: Xcode doesn't remove old DerivedData; it accumulates over time
4. **macOS allows duplicate apps**: You can have the same app in multiple locations; both are indexed

## Impact

- ✅ Spotlight searches now show only one FlowPoke.app
- ✅ No confusion about which build to launch
- ✅ Development workflow is clearer
- ✅ Disk space freed up (DerivedData can be several GB)

## Related Issues

- See: [Widget Opacity Slider Not Working](../ui-bugs/widget-opacity-slider-debug-build-fix.md) - This cleanup solved that issue too

## Technical Notes

- DerivedData contains not just app bundles but also build logs, symbol files, and diagnostics
- Spotlight indexes all of this; excluding DerivedData from indexing can improve search performance
- On newer Macs with solid storage, cleaning DerivedData can recover 2-5 GB
- This is different from "Product > Clean Build Folder" in Xcode; that only cleans the current build, not old ones

## References

- [Xcode Build System Documentation](https://developer.apple.com/documentation/xcode)
- [macOS Spotlight Privacy Settings](https://support.apple.com/en-us/HT201554)
