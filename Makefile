#! mane -f
#

NAME	= update-main-ip

INSTALL	= install -D -Z -oroot -groot
SYSTEMCTL = systemctl

SCRIPT	= /usr/lib/systemd/update-main-ip
SERVICE	= /etc/systemd/system/$(NAME).service
TIMER	= /etc/systemd/system/$(NAME).timer

all:
	@echo make install

install: $(SCRIPT) $(SERVICE) $(TIMER)

$(SCRIPT): $(notdir $(SCRIPT)).sh
	$(INSTALL) -m755 $< $@

$(SERVICE): $(notdir $(SERVICE))
	$(INSTALL) -m644 $< $@
	$(SYSTEMCTL) daemon-reload

$(TIMER): $(notdir $(TIMER))
	$(INSTALL) -m644 $< $@
	$(SYSTEMCTL) daemon-reload

### That's all, folks!
