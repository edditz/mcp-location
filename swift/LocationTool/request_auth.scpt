#!/usr/bin osascript

on run
    try
        do shell script "/Users/eddie/projects/mcp-location/bin/location-tool"
    on error errMsg
        return "Error: " & errMsg
    end try
end run
