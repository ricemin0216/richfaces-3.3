#!/usr/bin/env bash
set -euo pipefail
log() { printf '[policyguard-ci] %s\n' "$*"; }
log "richfaces: Maven 3.6.3 + dedupe pom + drop legacy maven-javascript-plugin (broken JS compressor); JDK 8"
curl -fsSL https://archive.apache.org/dist/maven/maven-3/3.6.3/binaries/apache-maven-3.6.3-bin.tar.gz -o /tmp/maven363.tgz
tar xzf /tmp/maven363.tgz -C /tmp
python - <<'PY'
import re
p = 'pom.xml'
s = open(p, encoding='utf-8', errors='replace').read()
m = re.search(r'<dependencyManagement>.*?</dependencyManagement>', s, re.S)
seg = m.group(0)
blocks = list(re.finditer(r'[ 	]*<dependency>.*?</dependency>', seg, re.S))
def key(b):
    g = re.search(r'<groupId>([^<]+)</groupId>', b)
    a = re.search(r'<artifactId>([^<]+)</artifactId>', b)
    return ((g.group(1).strip() if g else ''), (a.group(1).strip() if a else ''))
last = {}
for i, b in enumerate(blocks):
    last[key(b.group(0))] = i
out, pos = [], 0
for i, b in enumerate(blocks):
    out.append(seg[pos:b.start()])
    if i == last[key(b.group(0))]:
        out.append(b.group(0))
    pos = b.end()
out.append(seg[pos:])
s = s.replace(seg, ''.join(out))
open(p, 'w', encoding='utf-8').write(s)
print('deduped dependencyManagement entries:', len(blocks), '->', len(last))
p2 = 'framework/impl/pom.xml'
s2 = open(p2, encoding='utf-8', errors='replace').read()
s3 = re.sub(r'<plugin>\s*<groupId>org\.richfaces\.cdk</groupId>\s*<artifactId>maven-javascript-plugin</artifactId>.*?</plugin>', '', s2, flags=re.S)
open(p2, 'w', encoding='utf-8').write(s3)
print('removed maven-javascript-plugin:', s3 != s2)
PY
/tmp/apache-maven-3.6.3/bin/mvn -B -ntp -pl framework/impl -am test -DfailIfNoTests=false
if command -v syft >/dev/null 2>&1; then
  log "generating SBOM"
  syft dir:. -o cyclonedx-json=sbom.cdx.json
else
  log "syft not installed; SBOM step skipped"
fi
log "done"
