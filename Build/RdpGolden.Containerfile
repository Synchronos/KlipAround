ARG NATIVE_IMAGE=kliparound-native-test:local
FROM ${NATIVE_IMAGE}

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        dbus-x11 freerdp2-x11 openssl xauth xorgxrdp xrdp xterm \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash kliptest \
    && printf '%s\n' 'exec xterm' > /home/kliptest/.xsession \
    && chown kliptest:kliptest /home/kliptest/.xsession \
    && rm -f /etc/xrdp/key.pem /etc/xrdp/cert.pem /etc/xrdp/rsakeys.ini \
        /etc/ssl/private/ssl-cert-snakeoil.key /etc/ssl/certs/ssl-cert-snakeoil.pem

COPY KlipAround.psd1 KlipAround.psm1 /opt/kliparound/
COPY Private/ /opt/kliparound/Private/
COPY Public/ /opt/kliparound/Public/
COPY lib/ /opt/kliparound/lib/
COPY Build/RdpClipboardEndpoint.ps1 /opt/kliparound/Build/
