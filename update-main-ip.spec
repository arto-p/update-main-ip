Name:           update-main-ip
Version:        1.5
Release:        2%{?dist}
Summary:        Update the "main" ip address if it changed
Group:          System Tools/Networking
License:        MIT
Url:            https://arto.homeunix.org/%{name}
Source:         %{name}-%{version}.tar.gz
Requires:       zsh, systemd >= 256, zsh-completions >= 0.36.1
Requires:       bind9-next-utils, coreutils, openssh-clients
Requires:       util-linux, sed, bind9-next, util-linux-core
BuildRequires:  systemd-rpm-macros
BuildArch:      noarch

%global debug_package %{nil}

%description
Systemd service and timer for periodically chackig and updating the "main"
ip address of the domain.

%prep
%setup -q
%build
%install
%{__install} -D -Z -m644 %{name}.service $RPM_BUILD_ROOT%{_unitdir}/%{name}.service
%{__install} -D -Z -m644 %{name}.timer   $RPM_BUILD_ROOT%{_unitdir}/%{name}.timer
%{__install} -D -Z -m755 %{name}.zsh     $RPM_BUILD_ROOT%{_systemd_util_dir}/systemd-%{name}

%post
%systemd_post %{name}.service %{name}.timer

%preun
%systemd_preun %{name}.service %{name}.timer

%postun
%systemd_postun_with_restart %{name}.service %{name}.timer

%files
%doc README.md
%license LICENSE
%{_unitdir}/%{name}.service
%{_unitdir}/%{name}.timer
%{_systemd_util_dir}/systemd-%{name}

%changelog
* Mon Dec 14 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.5-2
- Fixed small typos for floack command.

* Sun Dec 13 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.2-2
- Add systemd macroses for post-operations.

* Sat Dec 12 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.2-1
- Lock file operations.

* Sat Dec 12 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.2-1
- Change timer peremeters.

* Sat Dec 12 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.2-1
- Remove backup files if operation suceeded.

* Sat Dec 12 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.1-1
- The big cumulative patch.

* Sat Dec 12 2026 Artur Penttinen <artur.penttinen@gmail.com>  1.0-1
- Initial release RPM
