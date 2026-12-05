# Report card: bin/fleet-tailnet + Fleet.app tailnet probe (2026-12-06)
# Seed: Esa — "instead of hardcoding the names, we use tailscale ... teach fleet.app to run the probe-work."
Feature: Fleet finds every machine through Tailscale and probes it, whatever OS it runs

  @hw-verified
  Scenario: Machines come from Tailscale, not from names in the repo
    Given `tailscale status --json` lists bluefield-bg-engine (linux), cloudcitymacmini (macOS), zbook (windows), an iPhone
    When I run `fleet-tailnet --list`
    Then all four are listed with OS, online state and Tailscale IP

  @hw-verified
  Scenario: Each OS is probed its own way over SSH
    When I run `fleet-tailnet`
    Then zbook (Windows, PowerShell) reports HP ZBook 15 G4, i7-7820HQ, 15 GB RAM, Quadro M2200 4 GB, ollama qwen3:4b/8b
    And bluefield (Linux) reports Threadripper 1950X, 213 GB RAM, RTX 3060 Ti 8 GB, Fedora 42, ollama + vllm models
    And the Mini (macOS) gets the full machine-card piped over SSH
    And the offline iPhone is skipped
    And a Mac's own fresh self-published card is never overwritten

  @hw-verified
  Scenario: Fleet.app runs the probe
    Given Fleet.app is open
    Then it probes on launch and every 10 minutes, and the antenna button probes on demand
    And Linux/Windows cards show GPU + VRAM, OS version and local models, with no Mac-only rows or eppc apps

  @built
  Scenario: No personal device names in the public repo
    Then SSH users per host live in ~/.config/fleet/config.json "tailnet_users" (local, uncommitted)
    And bin/fleet's LAN-only Macs moved to "lan_hosts" in the same local file

  @hw-verified
  Scenario: A Mac's card lists the models it serves
    When machine-card runs on the Mini
    Then shape.models lists ollama qwen2.5vl:7b, glm-ocr (loaded), MLX Qwen3-4B on :8080 (loaded, 4.6 GB), GLM-OCR on :8081 (loaded, 2.4 GB)
    And models that are only in the HF cache (Qwen3-14B, Qwen3.6-27B) are NOT listed as served
    And Fleet.app shows a Models row for every OS

  @hw-verified
  Scenario: Installed is not running
    When fleet-tailnet probes Linux/Windows
    Then every model is marked "(loaded)" (ollama ps / vLLM serving) or "(installed)" (on disk only)
    And on 2026-12-06 00:3x the ZBook showed both qwen3 models "(installed)" and Bluefield's vLLM Qwen2.5-7B-AWQ "(loaded)"
