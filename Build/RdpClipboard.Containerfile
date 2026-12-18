FROM kliparound-native-test:local

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends xrdp xorgxrdp xterm dbus-x11 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash kliptest \
    && printf '%s\n' 'exec xterm' > /home/kliptest/.xsession \
    && chown kliptest:kliptest /home/kliptest/.xsession
