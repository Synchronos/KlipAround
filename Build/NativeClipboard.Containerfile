ARG POWERSHELL_IMAGE=mcr.microsoft.com/powershell:7.5-ubuntu-24.04@sha256:042240d57ec9e47e511033b92625a8d95875ee5860af3015992c248b58a8be81
FROM ${POWERSHELL_IMAGE}

ARG POWERSHELL_ARCHIVE_URL=
ARG POWERSHELL_ARCHIVE_SHA256=
ARG PESTER_VERSION=6.2.0

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates curl xclip xvfb \
    && rm -rf /var/lib/apt/lists/*

RUN if [ -n "$POWERSHELL_ARCHIVE_URL" ]; then \
        test -n "$POWERSHELL_ARCHIVE_SHA256" \
        && curl -fsSL "$POWERSHELL_ARCHIVE_URL" -o /tmp/powershell.tar.gz \
        && echo "$POWERSHELL_ARCHIVE_SHA256  /tmp/powershell.tar.gz" | sha256sum -c - \
        && rm -rf /opt/microsoft/powershell/7/* \
        && tar -xzf /tmp/powershell.tar.gz -C /opt/microsoft/powershell/7 \
        && chmod +x /opt/microsoft/powershell/7/pwsh \
        && rm /tmp/powershell.tar.gz; \
    fi

RUN pwsh -NoLogo -NoProfile -Command \
    "Set-PSRepository -Name PSGallery -InstallationPolicy Trusted; Install-Module Pester -RequiredVersion '$PESTER_VERSION' -Scope AllUsers -Force -ErrorAction Stop; Import-Module Pester -RequiredVersion '$PESTER_VERSION' -ErrorAction Stop"
