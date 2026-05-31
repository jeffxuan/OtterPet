#!/usr/bin/env bash
set -euo pipefail

open /Applications/NeteaseMusic.app
sleep 1

osascript <<'APPLESCRIPT'
tell application "System Events"
  repeat 30 times
    if exists process "NeteaseMusic" then exit repeat
    delay 0.1
  end repeat
  if not (exists process "NeteaseMusic") then error "NeteaseMusic process not found"
  tell process "NeteaseMusic"
    set foundPlay to false
    set foundNext to false
    set foundPrevious to false
    repeat with menuBarItem in menu bar items of menu bar 1
      try
        repeat with menuItem in menu items of menu of menuBarItem
          set itemName to name of menuItem
          if itemName is "Play" or itemName is "Pause" or itemName is "播放" or itemName is "暂停" then set foundPlay to true
          if itemName is "Next" or itemName is "下一首" then set foundNext to true
          if itemName is "Previous" or itemName is "上一首" then set foundPrevious to true
        end repeat
      end try
    end repeat
    if foundPlay is false then error "missing Play/Pause menu item"
    if foundNext is false then error "missing Next menu item"
    if foundPrevious is false then error "missing Previous menu item"
  end tell
end tell
APPLESCRIPT

echo "ok NeteaseMusic menu controls"
