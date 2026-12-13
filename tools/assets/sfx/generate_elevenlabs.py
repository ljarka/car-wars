#!/usr/bin/env python3
"""Generate Car Wars SFX via the ElevenLabs Sound Generation API.

Reads ELEVENLABS_API_KEY from the environment or ~/.config/carwars/elevenlabs.env
(never stored in git). Outputs trimmed, loudness-normalized OGG Vorbis files into
game/assets/generated/sfx/. Skips existing files unless --force or --only is passed.

Usage:
  python3 tools/assets/sfx/generate_elevenlabs.py
  python3 tools/assets/sfx/generate_elevenlabs.py --only spc_compactor --force
"""
from __future__ import annotations

import argparse
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "game" / "assets" / "generated" / "sfx"
ENV_FILE = pathlib.Path.home() / ".config" / "carwars" / "elevenlabs.env"
API_URL = "https://api.elevenlabs.io/v1/sound-generation"

MANIFEST: list[dict[str, object]] = [
    {"name": "boost_ignite", "dur": 1.6, "inf": 0.45,
     "prompt": "Turbo nitro boost ignition and roaring exhaust whoosh on a 1970s muscle car, arcade racing game SFX"},
    {"name": "explosion_0", "dur": 1.8, "inf": 0.45,
     "prompt": "Punchy arcade car combat missile explosion with metallic debris crunch, tight impact"},
    {"name": "explosion_1", "dur": 1.8, "inf": 0.45,
     "prompt": "Heavy fiery fuel barrel detonation with crisp bass punch and flame burst, arcade game SFX"},
    {"name": "ko_boom", "dur": 2.4, "inf": 0.5,
     "prompt": "Cinematic deep sub-bass slow-motion car takedown explosion impact with shattering metal wreck"},
    {"name": "wpn_machine_gun", "dur": 0.6, "inf": 0.7,
     "prompt": "Single realistic heavy mounted machine gun gunshot, loud sharp gunpowder crack with a deep punchy bass muzzle blast and metallic bolt clack, close microphone, very short tight outdoor decay, no long echo, no ringing"},
    {"name": "wpn_autocannon", "dur": 1.0, "inf": 0.65,
     "prompt": "Close microphone outdoor recording of a single massive 25mm heavy rotary autocannon shot, thunderous deep chest-punching muzzle blast, fierce metallic steel breech bark and short gritty outdoor decay, realistic military cannon"},
    {"name": "wpn_sky_mortar", "dur": 1.6, "inf": 0.6,
     "prompt": "Large firework mortar shell launching from a steel tube: deep explosive thump bang first, immediately followed by a loud roaring rising rocket whoosh and fiery crackle ascending into the sky, realistic pyrotechnics, no cartoon whistle"},
    {"name": "wpn_homing_missile", "dur": 1.1, "inf": 0.5,
     "prompt": "Vehicle homing missile launch whoosh and sharp rocket motor ignition hiss, immediate attack"},
    {"name": "wpn_rocket_salvo", "dur": 1.0, "inf": 0.5,
     "prompt": "Rapid triple micro-rocket salvo whoosh launch from a vehicle launcher, punchy arcade SFX"},
    {"name": "wpn_mine_drop", "dur": 0.6, "inf": 0.5,
     "prompt": "Heavy metallic proximity landmine clank dropping on asphalt with a short high-tech arming beep"},
    {"name": "spc_compactor", "dur": 1.8, "inf": 0.5,
     "prompt": "Heavy hydraulic garbage truck steel compactor jaws slamming shut and crushing car metal with sparks"},
    {"name": "spc_compactor_crush", "dur": 1.4, "inf": 0.55,
     "prompt": "Rhythmic heavy hydraulic steel compactor crushing a car chassis with loud groaning bent sheet metal, snapping bolts and electric sparks, arcade vehicular combat SFX"},
    {"name": "incoming_alarm", "dur": 0.5, "inf": 0.6,
     "prompt": "Urgent 1970s retro analog cockpit radar missile lock warning double beep alarm, sharp clear high-mid electronic tone audible on phone speakers, arcade combat SFX"},
    {"name": "ui_denied", "dur": 0.5, "inf": 0.65,
     "prompt": "Soft warm gentle two-note descending muted wooden marimba and mellow felt pluck tap for an empty gauge or unavailable ability in a game UI, subtle pleasant friendly soft thud, no harsh buzzer, no alarm, no screech"},
    {"name": "countdown_beep", "dur": 0.5, "inf": 0.65,
     "prompt": "Single soft warm pleasant rounded acoustic marimba and mellow analog synth pluck tone for a game countdown tick, gentle smooth attack, warm woody low-mid resonance, friendly and non-harsh UI chime, no harsh electronic buzz"},
    {"name": "countdown_go", "dur": 0.7, "inf": 0.65,
     "prompt": "Warm pleasant upbeat bright major chord acoustic chime and mellow retro Rhodes electric piano stab for a race start GO signal, smooth friendly harmonic decay, clean studio game UI sound, no harsh horn or siren"},
    {"name": "spc_twin_plasma", "dur": 1.1, "inf": 0.5,
     "prompt": "Twin high-energy retro sci-fi plasma cannon blast with electric bass zap, arcade combat SFX"},
    {"name": "spc_bass_quake", "dur": 1.6, "inf": 0.5,
     "prompt": "Massive car subwoofer ground shockwave boom with rattling seismic bass drop, arcade game SFX"},
    {"name": "spc_swarm_storm", "dur": 1.4, "inf": 0.5,
     "prompt": "Rapid volley of six micro-missiles launching vertically in quick succession with crisp whooshes"},
    {"name": "spc_star_cannon", "dur": 1.3, "inf": 0.55,
     "prompt": "Heavy retro 1970s arcade vehicle star cannon blast: deep thunderous artillery cannon thump fused with a bright shimmering golden cosmic energy surge and spinning metallic chime whoosh, powerful game SFX"},
    {"name": "pickup_crate", "dur": 0.7, "inf": 0.5,
     "prompt": "Bright punchy retro arcade weapon crate pickup chime with crisp wooden latch click"},
    {"name": "guardrail_break", "dur": 1.0, "inf": 0.5,
     "prompt": "Loud steel roadside guardrail snapping and tearing apart as a speeding car smashes through"},
    # Per-car seamless engine loops (crossfaded in ffmpeg, mid-range growl audible on phone speakers)
    {"name": "engine_prototype", "dur": 4.5, "inf": 0.65, "loop": 0.45, "engine_eq": True,
     "prompt": "Loud raw 1970s V8 muscle sedan exhaust growl and throaty mid-range engine purr at steady cruising RPM, audible raspy tailpipe rumble, close microphone recording, no silence"},
    {"name": "engine_crusher", "dur": 4.5, "inf": 0.6, "loop": 0.45, "engine_eq": True,
     "prompt": "Steady continuous heavy diesel garbage truck turbo V8 engine low rumble at constant RPM, no revving"},
    {"name": "engine_interceptor", "dur": 4.5, "inf": 0.65, "loop": 0.45, "engine_eq": True,
     "prompt": "Aggressive loud American V8 muscle coupe dual-exhaust roar and raspy mid-range camshaft growl at steady high-idle cruising RPM, close exhaust mic recording, powerful and gritty"},
    {"name": "engine_bruiser", "dur": 4.5, "inf": 0.6, "loop": 0.45, "engine_eq": True,
     "prompt": "Steady continuous powerful lifted off-road V8 pickup truck deep throbbing engine rumble at constant RPM"},
    {"name": "engine_viper", "dur": 4.5, "inf": 0.6, "loop": 0.45, "engine_eq": True,
     "prompt": "Steady continuous high-revving nimble desert combat buggy turbocharged engine hum at constant RPM"},
    # Realistic car body impacts & suspension landing
    {"name": "impact_light_0", "dur": 0.6, "inf": 0.72,
     "prompt": "Dry close-mic outdoor automotive foley recording of a car bumping into a concrete barrier at low speed: deep dull solid bumper thud, heavy muffled chassis thump and brief subtle sheet-metal flex, realistic real-world car impact, short tight outdoor decay, no glass breaking, no metallic ringing, no cartoon sound"},
    {"name": "impact_light_1", "dur": 0.6, "inf": 0.72,
     "prompt": "Dry close-mic outdoor automotive foley recording of a car fender glancing off a concrete curb and steel post: solid low-end rubber and plastic bumper knock, muted heavy steel body thud and brief rough scrape, realistic real-world car foley, very short decay, no glass shattering, no ringing, no reverb"},
    {"name": "impact_heavy_0", "dur": 1.0, "inf": 0.72,
     "prompt": "Realistic outdoor field recording of a car crashing hard into a solid concrete wall: powerful deep sub-bass chassis impact slam, heavy muffled crunch of crumpling steel bumper and hood, brief low-mid debris thud settling, authentic real-world automotive crash test foley, tight outdoor decay, no cheesy glass shatter, no explosion, no echo"},
    {"name": "impact_heavy_1", "dur": 1.0, "inf": 0.72,
     "prompt": "Realistic outdoor crash test foley recording of a heavy vehicle slamming into a concrete barrier at speed: thunderous deep solid body thump, dense muffled metallic fender crunch and heavy suspension jolt, authentic real-world car collision sound, tight outdoor decay, no cartoon clang, no ringing bell, no explosion"},
    {"name": "suspension_land_0", "dur": 0.7, "inf": 0.5,
     "prompt": "Heavy car shock absorber suspension compression thud and metal spring clunk landing from a jump"},
    {"name": "suspension_land_1", "dur": 0.7, "inf": 0.5,
     "prompt": "Off-road vehicle chassis suspension bottoming out with pneumatic shock hiss and metallic frame creak"},
    {"name": "garage_drop_0", "dur": 1.2, "inf": 0.65,
     "prompt": "Close microphone recording of a heavy 1970s muscle car dropping straight down onto a concrete garage floor on all four tires: deep punchy rubber tire thump, heavy steel chassis rattle and sheet-metal body clunk, immediately followed by hydraulic shock absorber compression hiss and stiff coil spring creak settling, realistic automotive foley, no glass breaking, no crash"},
    {"name": "garage_drop_1", "dur": 1.2, "inf": 0.65,
     "prompt": "Close microphone recording of a heavy off-road truck landing squarely on its four wheels on a concrete workshop floor: solid deep rubber tire slam, heavy steel coilover springs compressing with metallic clunk, hydraulic damper shock absorber hiss and heavy metal car body creaking as it settles, realistic mechanical automotive foley, no glass, no explosion"},
    {"name": "garage_drop_prototype", "dur": 1.2, "inf": 0.7,
     "prompt": "Realistic close-mic automotive foley recording inside a concrete garage: a heavy 1970s muscle sedan dropped from a car lift onto all four rubber tires, deep solid rubber tire thud on concrete floor, muted heavy steel body thump, damped shock absorber compression and subtle metal spring settle, authentic real-world car mechanics, no crash, no glass, no engine"},
    {"name": "garage_drop_crusher", "dur": 1.5, "inf": 0.65,
     "prompt": "Close microphone recording of a massive heavy armored garbage truck dropping onto a concrete warehouse floor: thunderous earth-shaking heavy truck tire slam, loud steel compactor body rattle, deep leaf-spring groan and heavy pneumatic air-brake shock hiss settling, realistic heavy truck foley, no explosion"},
    {"name": "garage_drop_interceptor", "dur": 1.0, "inf": 0.65,
     "prompt": "Close microphone recording of a low 1970s V8 muscle coupe dropping straight down onto a concrete garage floor on all four wide tires: crisp tight rubber tire thump, firm steel sports chassis clunk, immediately followed by short stiff hydraulic coilover shock absorber compression hiss and tight spring settle, realistic mechanical automotive foley, no glass breaking, no crash"},
    {"name": "garage_drop_bruiser", "dur": 1.3, "inf": 0.65,
     "prompt": "Close microphone recording of a heavy lifted 4x4 off-road pickup truck dropping onto a concrete floor on oversized knobby mud tires: deep heavy rubber slam, long-travel steel coilover springs compressing with solid metallic clunk and long hydraulic damper hiss settling, realistic off-road truck foley, no glass"},
    {"name": "garage_drop_viper", "dur": 0.8, "inf": 0.7,
     "prompt": "Dry close-mic foley of a light off-road buggy landing from a small jump onto hard ground on four tires: light springy rubber tire thump and quick coil spring suspension bounce settling, clean realistic automotive foley, no crash, no glass, no reverb"},
    {"name": "water_splash", "dur": 1.4, "inf": 0.65,
     "prompt": "Close outdoor field recording of a car driving fast into a shallow pond: deep heavy watery splash plunge on impact, immediately followed by wide rushing water spray hitting the tires and metal wheel arches, natural crisp water splash foley, no engine rev, no voices"},
    # Atmospheric 1970s arena background music loops (4 distinct tracks, stereo, crossfaded)
    {"name": "music_arena", "dur": 20.0, "inf": 0.55, "loop": 1.4, "stereo": True,
     "prompt": "Warm groovy 1970s instrumental funk-soul road trip soundtrack loop, smooth clean electric guitar groove, warm Rhodes electric piano chords, deep round bassline, crisp tight drums, catchy pleasant upbeat melody, easy on the ears, no harsh distortion, no vocals"},
    {"name": "music_arena_1", "dur": 20.0, "inf": 0.55, "loop": 1.2, "stereo": True,
     "prompt": "Gritty 1970s southern hard-rock instrumental car chase soundtrack loop, overdriven electric guitar power riff, heavy bass groove, driving rock drums, retro vehicular combat vibe, no vocals"},
    {"name": "music_arena_2", "dur": 20.0, "inf": 0.55, "loop": 1.2, "stereo": True,
     "prompt": "Tense dusk 1970s highway pursuit instrumental synth-rock loop, pulsing analog bass, gritty fuzz guitar lead, crisp snare and hi-hat beat, retro arcade action vibe, no vocals"},
    {"name": "music_arena_3", "dur": 20.0, "inf": 0.55, "loop": 1.2, "stereo": True,
     "prompt": "Upbeat dusty 1970s outlaw desert rock instrumental soundtrack loop, twangy slide electric guitar, groovy slapped bass, stomping rock drums, Vigilante 8 demolition derby vibe, no vocals"},
]


def load_api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if key:
        return key
    if ENV_FILE.is_file():
        for raw in ENV_FILE.read_text(encoding="utf-8").splitlines():
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("export "):
                line = line[len("export "):].strip()
            if "=" in line:
                k, v = line.split("=", 1)
                if k.strip() == "ELEVENLABS_API_KEY":
                    return v.strip().strip('"').strip("'")
            elif len(line) > 16 and " " not in line:
                return line
    raise SystemExit(f"ELEVENLABS_API_KEY not found in env or {ENV_FILE}")


def fetch_mp3(api_key: str, prompt: str, dur: float, inf: float) -> bytes:
    payload = json.dumps({
        "text": prompt,
        "duration_seconds": dur,
        "prompt_influence": inf,
    }).encode("utf-8")
    req = urllib.request.Request(
        API_URL,
        data=payload,
        headers={
            "xi-api-key": api_key,
            "Content-Type": "application/json",
            "Accept": "audio/mpeg",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.read()
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")[:300]
        raise SystemExit(f"ElevenLabs API error {exc.code}: {body}") from exc


def process_to_mp3(mp3_bytes: bytes, out_path: pathlib.Path, loop_s: float = 0.0,
                   stereo: bool = False, engine_eq: bool = False) -> None:
    with tempfile.NamedTemporaryFile(suffix=".mp3", delete=False) as tmp:
        tmp.write(mp3_bytes)
        tmp_path = pathlib.Path(tmp.name)
    try:
        ch = "2" if stereo else "1"
        br = "160k" if stereo else "128k"
        eq = "highpass=f=110,equalizer=f=420:t=q:w=1.0:g=5," if engine_eq else ""
        if loop_s > 0.0:
            # Make a seamless loop: skip initial 0.15s attack, crossfade tail into head.
            probe = subprocess.check_output([
                "ffprobe", "-v", "error", "-show_entries", "format=duration",
                "-of", "default=noprint_wrappers=1:nokey=1", str(tmp_path),
            ], text=True).strip()
            total = max(loop_s * 2.5, float(probe))
            body_end = total - loop_s
            fc = (
                f"[0:a]atrim=start=0.15:end={body_end:.3f},asetpts=PTS-STARTPTS[body];"
                f"[0:a]atrim=start={body_end:.3f}:end={total:.3f},asetpts=PTS-STARTPTS[tail];"
                f"[tail][body]acrossfade=d={loop_s:.3f}:c1=tri:c2=tri,{eq}loudnorm=I=-14:TP=-1.5:LRA=11[out]"
            )
            cmd = [
                "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(tmp_path), "-filter_complex", fc, "-map", "[out]",
                "-ac", ch, "-ar", "44100", "-c:a", "libmp3lame", "-b:a", br, str(out_path),
            ]
        else:
            af = f"silenceremove=start_periods=1:start_threshold=-45dB:detection=peak,{eq}loudnorm=I=-16:TP=-1.5:LRA=11"
            cmd = [
                "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(tmp_path), "-af", af, "-ac", ch, "-ar", "44100",
                "-c:a", "libmp3lame", "-b:a", br, str(out_path),
            ]
        subprocess.run(cmd, check=True)
    finally:
        tmp_path.unlink(missing_ok=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", help="Comma-separated sound names to generate")
    ap.add_argument("--force", action="store_true", help="Regenerate even if output exists")
    args = ap.parse_args()
    only = {s.strip() for s in args.only.split(",")} if args.only else None
    api_key = load_api_key()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    generated = 0
    for item in MANIFEST:
        name = str(item["name"])
        if only and name not in only:
            continue
        out_path = OUT_DIR / f"{name}.mp3"
        if out_path.exists() and not args.force:
            print(f"[skip] {name}.mp3 (exists)")
            continue
        print(f"[gen]  {name}.mp3 ({item['dur']}s)...", flush=True)
        mp3 = fetch_mp3(api_key, str(item["prompt"]), float(item["dur"]), float(item["inf"]))
        process_to_mp3(mp3, out_path, float(item.get("loop", 0.0)),
                       bool(item.get("stereo", False)), bool(item.get("engine_eq", False)))
        size_kb = out_path.stat().st_size / 1024.0
        print(f"[ok]   {name}.mp3 ({size_kb:.1f} KB)", flush=True)
        generated += 1
    print(f"Done: {generated} generated in {OUT_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
