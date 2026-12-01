%global debug_package %{nil}
%{!?_unitdir:%global _unitdir /usr/lib/systemd/system}

Name:           zerotier-one
Version:        1.16.2
Release:        1.jvn%{?dist_tag}
Summary:        ZeroTier network virtualization service (JVN custom planet)

License:        MPL-2.0 AND LicenseRef-ZeroTier-Source-Available
URL:            https://www.zerotier.com
Vendor:         JVN
Source0:        %{name}-%{version}.tar.gz

%if 0%{?suse_version}
%if 0%{?suse_version} == 1500
BuildRequires:  gcc13 gcc13-c++ make cargo libopenssl-devel systemd-rpm-macros
%else
BuildRequires:  gcc-c++ make cargo libopenssl-devel systemd-rpm-macros
%endif
Requires(pre):  shadow
%{?systemd_ordering}
%else
BuildRequires:  gcc-c++ make cargo openssl-devel systemd-rpm-macros
Requires(pre):  shadow-utils
%{?systemd_ordering}
%endif

%description
ZeroTier is a software defined networking layer for Earth.

This JVN build is based on ZeroTier One %{version} with the custom JVN
planet embedded directly into the default world configuration.

%prep
%setup -q -n %{name}-%{version}

%build
%if 0%{?suse_version} == 1500
make CC=gcc-13 CXX=g++-13 ZT_USE_MINIUPNPC=1 %{?_smp_mflags} ZT_OFFICIAL=1 ZT_NONFREE=1 one
%else
make ZT_USE_MINIUPNPC=1 %{?_smp_mflags} ZT_OFFICIAL=1 ZT_NONFREE=1 one
%endif

%pre
/usr/bin/getent passwd zerotier-one >/dev/null || /usr/sbin/useradd -r -d /var/lib/zerotier-one -s /sbin/nologin zerotier-one
%if 0%{?suse_version}
%service_add_pre %{name}.service
%endif

%install
rm -rf %{buildroot}
make install DESTDIR=%{buildroot}
mkdir -p %{buildroot}%{_unitdir}
install -m 0644 debian/zerotier-one.service %{buildroot}%{_unitdir}/%{name}.service

%files
%license LICENSE-MPL.txt LICENSE.txt nonfree/LICENSE.md
%doc README.md
%{_sbindir}/zerotier-one
%{_sbindir}/zerotier-cli
%{_sbindir}/zerotier-idtool
%{_mandir}/man8/zerotier-one.8*
%{_mandir}/man1/zerotier-cli.1*
%{_mandir}/man1/zerotier-idtool.1*
%dir /var/lib/zerotier-one
/var/lib/zerotier-one/zerotier-one
/var/lib/zerotier-one/zerotier-cli
/var/lib/zerotier-one/zerotier-idtool
/var/lib/zerotier-one/zerotier-one.te
%{_unitdir}/%{name}.service

%post
%if 0%{?suse_version}
%service_add_post %{name}.service
%else
%systemd_post %{name}.service
%endif

%preun
%if 0%{?suse_version}
%service_del_preun %{name}.service
%else
%systemd_preun %{name}.service
%endif

%postun
%if 0%{?suse_version}
%service_del_postun %{name}.service
%else
%systemd_postun_with_restart %{name}.service
%endif

%changelog
* Fri Nov 27 2026 JVN Builder <builder@jvn.local> - 1.16.2-1.jvn
- Build ZeroTier One 1.16.2 with custom JVN planet embedded in node/Topology.cpp
- Add multi-distro RPM packaging support for openSUSE, SUSE, RHEL, CentOS Stream, Rocky Linux, and AlmaLinux
