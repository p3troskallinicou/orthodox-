"""Check a built Orthodox+ app, including its widget extension."""

import argparse
from pathlib import Path
import plistlib
import re
import subprocess


def require(ok, message):
    if not ok:
        raise SystemExit("FAIL: " + message)


def greek_only_release(root):
    # Read the expected edition from the project. Missing files must never
    # turn a broken bilingual package into an apparently valid Greek release.
    project = root / "Klimax.xcodeproj/project.pbxproj"
    plist = plistlib.loads(subprocess.check_output(["plutil", "-convert", "xml1", "-o", "-", project]))
    objects = plist["objects"]
    configs = objects[objects[plist["rootObject"]]["buildConfigurationList"]]["buildConfigurations"]
    release = next(objects[key]["buildSettings"] for key in configs if objects[key]["name"] == "Release")
    flags = release.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "")
    return "GREEK_ONLY" in (flags.split() if isinstance(flags, str) else flags)


def check_greek_resources(root, app):
    # Checks both Greek string tables, English exclusions and the four
    # catalogues against their sources with only English fields removed.
    subprocess.run(["node", "Scripts/test-interface-language.mjs", app.resolve()], cwd=root, check=True)
    for path in app.rglob("*"):
        require(not path.name.lower().startswith(("christmas-2026", "christmas26")),
                "seasonal resource " + str(path))
        if path.suffix == ".car":
            assets = subprocess.check_output(["assetutil", "--info", path])
            require(b"Christmas26" not in assets, "seasonal artwork in " + str(path))
        elif path.name == "Localizable.strings" or path.suffix == ".md":
            if path.name == "Localizable.strings":
                text = subprocess.check_output(["plutil", "-convert", "xml1", "-o", "-", path]).decode()
            else:
                text = path.read_text(encoding="utf-8")
            for phrase in ("Χριστούγεννα 2026", "Στον δρόμο για τη Βηθλεέμ", "χριστουγεννιάτικες κάρτες"):
                require(phrase.lower() not in text.lower(), "seasonal announcement in " + str(path))


def check_target(target, shared_only, greek_only):
    info = plistlib.loads((target / "Info.plist").read_bytes())
    require(info.get("UIDeviceFamily") == [1], target.name + " must target iPhone only")
    privacy = plistlib.loads((target / "PrivacyInfo.xcprivacy").read_bytes())
    reasons = {
        reason
        for entry in privacy["NSPrivacyAccessedAPITypes"]
        if entry["NSPrivacyAccessedAPIType"] == "NSPrivacyAccessedAPICategoryUserDefaults"
        for reason in entry["NSPrivacyAccessedAPITypeReasons"]
    }
    needed = {"1C8F.1"} if shared_only else {"1C8F.1", "CA92.1"}
    require(needed <= reasons, target.name + " missing defaults privacy reason")
    executable = (target / info["CFBundleExecutable"]).read_bytes()
    debug = target / (info["CFBundleExecutable"] + ".debug.dylib")
    if debug.is_file():
        executable += debug.read_bytes()
    require(not re.search(rb"Bearer [A-Za-z0-9._~+/=-]{24,}", executable),
            "Check embedded access credentials in " + target.name)
    if greek_only:
        for marker in (b"christmas-2026", b"Christmas26", b"ChristmasJourney", b"ChristmasCollection",
                       b"collection.christmas2026", b"logos.christmas"):
            require(marker not in executable, "seasonal event still compiled into " + target.name)
    if shared_only:
        for kind in ("Klimax.Today.streaks", "Klimax.Today.consistency"):
            require(kind.encode() in executable, "missing widget " + kind)
    else:
        # Swift can inline short literals such as the storage directory name.
        # Check the compiled store, its UI and the network failure path instead.
        for component in ("HomilyDownloads", "HomilyDownloadButton", "Η λήψη απέτυχε."):
            require(component.encode() in executable, "missing audio download component " + component)
        require(b"orthodox.localReminderTimes.v1" in executable, "missing local notification preferences")
        require("Διαγραφή λήψης".encode() in executable, "missing download removal control")
        require("audio" in info.get("UIBackgroundModes", []), "missing background playback")
        for purpose in ("NSPhotoLibraryAddUsageDescription", "NSCameraUsageDescription"):
            require(info.get(purpose, "").strip(), "missing " + purpose)
        require(not any(key.startswith("NSLocation") for key in info), "disabled map still declares location")
        for api in (b"startUpdatingLocation", b"requestWhenInUseAuthorization", b"ChurchLocationManager"):
            require(api not in executable, "inactive location code still packaged")
        require(b"p3troskallinicou.github.io/orthodoxplusapp/" in executable, "missing link to public pages")
    return info["CFBundleShortVersionString"], info["CFBundleVersion"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", required=True, type=Path, help="Path to Klimax.app")
    app = parser.parse_args().bundle
    root = Path(__file__).resolve().parents[1]
    greek_only = greek_only_release(root)
    version = check_target(app, False, greek_only)
    require(check_target(app / "PlugIns/WidgetsExtension.appex", True, greek_only) == version,
            "app and widget versions differ")
    require(not any(app.rglob("Athos6191.mp3")), "unexpected bundled episode")
    source = root / "Klimax"
    require((app / "PlugIns/WidgetsExtension.appex/fasting.json").read_bytes() == (source / "fasting.json").read_bytes(),
            "widget fasting rules differ from the app")
    outlines = {}
    resources = ["Support.md", "PrivacyPolicy.md", "athos-audio.json", "saint-quizzes.json",
                 "fasting.json", "saint-sayings.json", "scripture-study.json"]
    if greek_only:
        check_greek_resources(root, app)
    else:
        resources.extend(["Support-en.md", "PrivacyPolicy-en.md", "services.en.json",
                          "prayers.json", "saints.json", "scripture.json"])
    for name in resources:
        data = (app / name).read_bytes()
        require(data == (source / name).read_bytes(), "stale resource " + name)
        if name.endswith(".md"):
            text = data.decode().lower()
            require("mailto:orthodoxplusapp@gmail.com" in text and "github.com/issues" not in text,
                    "incorrect contact in " + name)
            require("petros kallinicou" in text and "demetris papapetrou" in text, "missing publisher or credit")
            # The privacy disclosures still reference the original Greek controls in both languages.
            english_guide = name == "Support-en.md"
            downloads = "audio → downloads" if english_guide else "λήψεις"
            notifications = "you → notifications" if english_guide else "ειδοποιήσεις"
            require(downloads in text and "chatgpt.site" not in text,
                    "outdated audio instructions in " + name)
            require(notifications in text, "missing notification guidance in " + name)
            outlines[name] = [s.split(" ")[0] for s in text.splitlines() if s.startswith("#")]
            if name.startswith("Support"):
                guide = text.strip().split("\n\n")
                en = english_guide
                if greek_only:
                    sections = ("σήμερα", "άθως tv", "λόγος", "προσευχή", "προφίλ", "επικοινωνία")
                elif en:
                    sections = ("today", "athos tv and audio", "logos", "prayer", "you", "contact")
                else:
                    sections = ("today", "athos tv και audio", "λόγος", "prayer", "you", "επικοινωνία")
                for section in sections:
                    heading = "## " + section
                    require(heading in guide and guide[guide.index(heading) + 1].startswith("### "),
                            "missing support topics in " + section)
                questions = [i for i, line in enumerate(guide) if line.startswith("### ")]
                require(len(questions) >= 34, "incomplete support guide")
                require(len(questions) == len(set(guide[i] for i in questions)), "duplicate question in guide")
                require(all(i + 1 < len(guide) and not guide[i+1].startswith("#") for i in questions),
                        "unanswered question in guide")
                if greek_only:
                    require("«προφίλ» → ειδοποιήσεις" in text and "«ήχος» → λήψεις" in text,
                            "missing Greek notification or download instructions")
                    require("→ γλώσσα" not in text, "unexpected language switch in Greek support")
                else:
                    language_path = "you → language" if en else "you → γλώσσα"
                    reading_language = "in greek" if en else "στα ελληνικά"
                    require(any(language_path in guide[i+1] and reading_language in guide[i+1] for i in questions),
                            "missing interface and reading language guidance in " + name)
            else:
                for label in ("https://www.youtube.com/t/terms", "https://policies.google.com/privacy",
                              "https://www.sanity.io/legal/privacy", "caveat.myhideout.online",
                              "github pages", "90 ", "youtube api", "gmail", "https://www.edpb.europa.eu/about-edpb/about-edpb/members_en#cy"):
                    require(label in text, "missing disclosure " + label + " in " + name)
    if not greek_only:
        for page in ("Support", "PrivacyPolicy"):
            require(outlines[page + ".md"] == outlines[page + "-en.md"], "language mismatch " + page)
    print(f"PASS: {version[0]} ({version[1]}) app and widget, privacy, support, reminders, downloads and resources")


if __name__ == "__main__":
    main()
