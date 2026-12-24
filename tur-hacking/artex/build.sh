TERMUX_PKG_HOMEPAGE="https://github.com/BaaRai/ARTEX"
TERMUX_PKG_DESCRIPTION="A self-hosted, LLM-driven penetration testing platform"
TERMUX_PKG_LICENSE="AGPL-3.0"
TERMUX_PKG_MAINTAINER="@termux-user-repository"
TERMUX_PKG_VERSION="0.7.2"
TERMUX_PKG_SRCURL="https://github.com/BaaRai/ARTEX/archive/refs/tags/v${TERMUX_PKG_VERSION}.tar.gz"
TERMUX_PKG_SHA256=6fee43af2f3566dd369ca604df9d14622653fc4ba146ef46b462c92eaeba641c
TERMUX_PKG_DEPENDS="postgresql"
TERMUX_PKG_ANTI_BUILD_DEPENDS="postgresql"
TERMUX_PKG_SUGGESTS="ollama"
TERMUX_PKG_BUILD_IN_SRC=true
TERMUX_PKG_AUTO_UPDATE=true
TERMUX_PKG_UPDATE_TAG_TYPE="newest-tag"
TERMUX_PKG_EXCLUDED_ARCHES="i686"

termux_step_pre_configure() {
	termux_setup_golang
	termux_setup_nodejs
}

termux_step_make() {
	:
}

termux_step_make_install() {
	local target="${GOOS}-${GOARCH}"

	./build.sh --release --target "${target/-/\/}"

	cp -f start.sh "dist/artex-${target}/start.sh"
	sed \
		-e "s|\"port\":.*|\"port\": 5432,|" \
		-e "s|\"skill_dir\":.*|\"skill_dir\": \"${TERMUX_PREFIX}/lib/artex/skills\",|" \
		config.example.json > "dist/artex-${target}/config.json"

	rm -fr "${TERMUX_PREFIX}/lib/artex"
	cp -fr "dist/artex-${target}" "${TERMUX_PREFIX}/lib/artex"

	cat << EOF > "${TERMUX_PREFIX}/bin/artex"
#!${TERMUX_PREFIX}/bin/sh
cd "${TERMUX_PREFIX}/lib/artex"
exec ./start.sh "\$@"
EOF
	chmod +x "${TERMUX_PREFIX}/bin/artex"
}

termux_step_create_debscripts() {
	cat << EOF > preinst
#!${TERMUX_PREFIX}/bin/sh
if [ -d "${TERMUX_PREFIX}/lib/artex" ]; then
	cd "${TERMUX_PREFIX}/lib/artex"
	if pg_isready; then
		echo "Stopping postgres"
		pg_ctl -D db stop -w
		exit
	fi
fi
if pg_isready; then
	echo "Stopping postgres"
	pkill postgres
fi
EOF
	chmod +x preinst

	cat << EOF > postinst
#!${TERMUX_PREFIX}/bin/sh
cd "${TERMUX_PREFIX}/lib/artex"
if [ ! -d db ]; then
	echo "Setting up postgresql db at \${PWD}/db with username=artex and blank password"
	pg_ctl -D db init -o "-U artex" -w
	pg_ctl -D db start -w
	createdb -U artex artex
fi
if pg_isready; then
	cat << EOL
artex has been set up. To continue:

	$ artex

EOL
fi
cat << EOL
Dangerous environment variables will be needed on Android
to run artex:

	ARTEX_ALLOW_UNISOLATED=1
	ARTEX_SANDBOX=off

To cold start artex:

	$ pg_ctl -D "${TERMUX_PREFIX}/lib/artex/db" stop -w
	$ pg_ctl -D "${TERMUX_PREFIX}/lib/artex/db" start -w
	$ artex

EOL
EOF
	chmod +x postinst
}
