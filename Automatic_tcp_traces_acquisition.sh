import os
import subprocess
import shutil
import sys
import urllib.parse

# ===== CONFIG =====
if os.geteuid() != 0:
    print(" Run as root: sudo python3 auto_live_tcp.py")
    sys.exit(1)

USER = "pi"
BASE = f"/home/{USER}/qut_auto"
SCRIPTS = f"{BASE}/scripts"
TRACES = f"{BASE}/traces"
TEMP_REPO = f"{BASE}/temp_repo"

def run(cmd):
    subprocess.run(cmd, shell=True)

print(" Fetching package list...")

# Clone metadata only
shutil.rmtree(TEMP_REPO, ignore_errors=True)
run(f"sudo -u {USER} git clone --filter=blob:none --no-checkout --depth 1 https://github.com/tanzirmehedi/DySec_Registry.git '{TEMP_REPO}' > /dev/null 2>&1")

# Extract file list ( MALICIOUS)
try:
    cmd = f"git -C '{TEMP_REPO}' ls-tree -r HEAD:'PyPI 1000 Malicious Packages' --name-only"
    result = subprocess.check_output(cmd, shell=True).decode()
    files = [f.strip() for f in result.split('\n') if f.strip()]
except Exception as e:
    print(" Git error:", e)
    sys.exit(1)

shutil.rmtree(TEMP_REPO, ignore_errors=True)

# Filter packages
packages = [f for f in files if f.endswith(('.tar.gz', '.zip', '.whl'))]
packages.sort()

#  TEST MODE (500–1000)
packages = packages[482:500]

print(f" Total packages: {len(packages)}")

# Repo path
repo_path = urllib.parse.quote("PyPI 1000 Malicious Packages")

for pkg in packages:
    print(f"\n Processing: {pkg}")

    safe_name = urllib.parse.quote(pkg)
    url = f"https://github.com/tanzirmehedi/DySec_Registry/raw/main/{repo_path}/{safe_name}"

    pkg_name = pkg.replace('.tar.gz','').replace('.zip','').replace('.whl','')
    pkg_dir = f"{TRACES}/{pkg_name}"

    os.makedirs(pkg_dir, exist_ok=True)

    venv = f"{BASE}/venv_{pkg_name}"
    log = f"{pkg_dir}/tcp.log"

    # Fresh venv
    shutil.rmtree(venv, ignore_errors=True)
    run(f"sudo -u {USER} python3 -m venv '{venv}'")

    # Run tracer
    run(f"bash '{SCRIPTS}/tcp_trace.sh' '{url}' '{log}' '{venv}'")

    # Cleanup
    run(f"sudo rm -rf '{venv}'")
    run(f"chown -R {USER}:{USER} '{pkg_dir}'")

print("\n DONE: TCP traces collected securely!")
