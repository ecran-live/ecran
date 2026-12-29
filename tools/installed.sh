#!/bin/bash
# What a Linux machine installs the server from, installed: the package by
# apt and the image by a container's engine, each out of a release that
# tools/release.sh built into a folder, and each then held to what
# docs/spec/on-linux.md says of it.
#
#   tools/installed.sh package <folder>   as root, on a machine that runs systemd: the package
#                                         installed, removed, installed again and purged
#   tools/installed.sh image <folder>     where Docker is: the image loaded, a container of it
#                                         started and stopped, and all of it removed
#
# IT CHANGES THE MACHINE IT RUNS ON: `package` installs and purges a package,
# and with it the records of a server installed there. It is for a machine
# that is thrown away afterwards, which is the CI's; nobody runs it on a
# machine they keep a server on.
#
# The server is kept to the machine, on its loopback, and announced to
# nobody: the network it runs on is not a home's.
set -eu

die() { echo "installed: $*" >&2; exit 1; }
# held says what is so, or ends everything with what is not.
held() { what=$1; shift; if "$@"; then echo "  so: $what"; else die "NOT so: $what"; fi; }
is() { [ "$1" = "$2" ] || { echo "    it is \"$1\", not \"$2\"" >&2; return 1; }; }
says() { echo "$1" | grep -Eq -- "$2"; }

release_of() {
  folder=$1
  [ -d "$folder" ] || die "$folder is no folder: the one a release was built into"
  list=$(ls "$folder"/ecran-*.txt 2>/dev/null | head -1)
  [ -f "$list" ] || die "no list of a release in $folder"
  version=$(awk '$1 == "version" { print $2 }' "$list")
  case $(uname -m) in x86_64) arch=amd64 ;; aarch64|arm64) arch=arm64 ;; *) die "no release is built for $(uname -m)" ;; esac
  program="ecran-server-$version-linux-$arch"
  listed=$(awk -v name="$program" '$3 == name { print $1 }' "$list")
  [ -n "$listed" ] || die "the list does not name $program"
}

# A server that was started a moment ago is given five seconds to listen.
answers() {
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    if curl -sf -m 5 "http://127.0.0.1:$1/v1/server" | grep -q '"product":"ecran"'; then return 0; fi
    sleep 0.5
  done
  return 1
}

package() {
  release_of "$1"
  [ "$(id -u)" = 0 ] || die "the package is installed as root"
  [ -d /run/systemd/system ] || die "this machine does not run systemd"
  deb="$folder/$program.deb"
  aside=/etc/systemd/system/ecran-server.service.d
  state() { systemctl show -p "$1" --value ecran-server.service; }
  told() { mkdir -p "$aside"; printf '[Service]\nEnvironment=%s\n' "$1" > "$aside/told.conf"; systemctl daemon-reload; }

  # As the machine's owner tells the server a variable: in a file of their
  # own beside the unit, which no package writes or takes away.
  told "ECRAN_LISTEN=127.0.0.1:32726 ECRAN_ANNOUNCE=off"

  echo "the package, installed by apt:"
  # apt ends its lines as a terminal's are ended.
  said=$(apt-get install -y "$deb" 2>&1 | tr -d '\r') || { echo "$said"; die "apt did not install $deb"; }
  held "the install says a first start's words, the word among them" says "$said" '^ +[A-Z2-7]{4}(-[A-Z2-7]{4}){7}$'
  held "it says where the server is opened, and how to read the words again" \
    eval 'says "$said" "^Open it at http://127.0.0.1:32726/$" && says "$said" "sudo journalctl -u ecran-server"'
  held "the service is started, and will be with the machine" eval 'is "$(state ActiveState)" active && is "$(systemctl is-enabled ecran-server)" enabled'
  pid=$(state MainPID)
  held "it runs as its own account" is "$(ps -o user= -p "$pid" | tr -d ' ')" ecran-server
  held "with no capability, and no way to more rights" \
    eval 'is "$(awk "/^CapEff/ { print \$2 }" /proc/$pid/status)" 0000000000000000 && is "$(awk "/^NoNewPrivs/ { print \$2 }" /proc/$pid/status)" 1'
  held "its records' folder is its account's alone" is "$(stat -c '%U %a' /var/lib/ecran-server)" "ecran-server 700"
  held "it answers" answers 32726
  held "its page asks for the word" eval 'curl -sf -m 5 http://127.0.0.1:32726/ | grep -q "Make this server yours"'
  held "the program installed is the list's own, byte for byte" is "$(sha256sum /usr/bin/ecran-server | cut -d" " -f1)" "$listed"
  held "dpkg finds every file as the package has it" is "$(dpkg --verify ecran-server 2>&1)" ""

  echo "a server that refuses to start:"
  told "ECRAN_LISTEN=127.0.0.1:32726 ECRAN_ANNOUNCE=perhaps"
  systemctl restart ecran-server || true
  sleep 7
  held "it stays ended, and is not started again and again" eval 'is "$(state ActiveState)" failed && is "$(state NRestarts)" 0'
  held "its last line says why" eval 'journalctl -u ecran-server -o cat --no-pager -n 3 | grep -q "^ecran-server: .*ECRAN_ANNOUNCE"'
  told "ECRAN_LISTEN=127.0.0.1:32726 ECRAN_ANNOUNCE=off"
  systemctl reset-failed ecran-server
  systemctl start ecran-server
  held "told what it reads, it runs again" answers 32726

  echo "removed:"
  apt-get remove -y ecran-server >/dev/null 2>&1 || die "apt did not remove it"
  held "the service is stopped and the program gone" eval '! systemctl is-active -q ecran-server && [ ! -e /usr/bin/ecran-server ]'
  held "the records stay" test -f /var/lib/ecran-server/lock

  echo "installed again:"
  apt-get install -y "$deb" >/dev/null 2>&1 || die "apt did not install it again"
  held "the service is started, and will be with the machine" eval 'is "$(state ActiveState)" active && is "$(systemctl is-enabled ecran-server)" enabled'
  held "it answers" answers 32726

  echo "purged:"
  apt-get purge -y ecran-server >/dev/null 2>&1 || die "apt did not purge it"
  held "the records are gone" test ! -e /var/lib/ecran-server
  rm -rf "$aside"
  systemctl daemon-reload
}

image() {
  release_of "$1"
  file="$folder/$program-image.tar"
  name="ecran-server:$version"
  gone() { docker rm -f -v ecran-installed >/dev/null 2>&1 || true; docker volume rm ecran-installed-records >/dev/null 2>&1 || true; docker rmi "$name" >/dev/null 2>&1 || true; }
  gone
  trap gone EXIT

  echo "the image, loaded by $(docker version --format 'Docker {{.Server.Version}}'):"
  said=$(docker load -i "$file" 2>&1) || { echo "$said"; die "the engine did not load $file"; }
  held "it is loaded under its name" says "$said" "$name"
  # On the machine's own network, as the docs have a container run: the
  # server then sees who asks it. Nothing of the image can be written, and
  # the server has no capability.
  docker run -d --name ecran-installed --network host --read-only --cap-drop ALL --security-opt no-new-privileges \
    -e ECRAN_LISTEN=127.0.0.1:32727 -e ECRAN_ANNOUNCE=off -v ecran-installed-records:/records "$name" >/dev/null
  held "it answers" answers 32727
  held "a container of it runs" is "$(docker inspect ecran-installed --format '{{.State.Status}}')" running
  held "its server is nobody of the machine's, and not root" is "$(docker inspect ecran-installed --format '{{.Config.User}}')" 65532:65532
  held "its lines have a first start's words" eval 'docker logs ecran-installed 2>&1 | grep -q "This server has no owner yet"'
  held "the program in it is the list's own, byte for byte" is "$(docker cp ecran-installed:/usr/bin/ecran-server - | tar -xO | sha256sum | cut -d" " -f1)" "$listed"
  docker stop ecran-installed >/dev/null
  held "stopped, it ended well" is "$(docker inspect ecran-installed --format '{{.State.ExitCode}}')" 0
}

case ${1:-} in
  package) [ $# -eq 2 ] || die "package <folder>"; package "$2" ;;
  image)   [ $# -eq 2 ] || die "image <folder>"; image "$2" ;;
  *) die "package <folder> | image <folder>" ;;
esac
echo "all of it is so."
