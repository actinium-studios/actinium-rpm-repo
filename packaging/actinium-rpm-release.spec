Name:           actinium-rpm-release
Version:        1.0
Release:        1
Summary:        DNF repository configuration for Actinium RPM
License:        MIT
URL:            https://rpm.actinium.top/
Source0:        actinium-rpm.repo
Source1:        LICENSE
BuildArch:      noarch

%description
Installs the repository configuration for Actinium RPM Repo.

%prep

%build

%install
install -Dpm0644 %{SOURCE0} %{buildroot}%{_sysconfdir}/yum.repos.d/actinium-rpm.repo
install -Dpm0644 %{SOURCE1} %{buildroot}%{_licensedir}/%{name}/LICENSE

%files
%config(noreplace) %{_sysconfdir}/yum.repos.d/actinium-rpm.repo
%license %{_licensedir}/%{name}/LICENSE
