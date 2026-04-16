######################### karşılaşıla hatalar ve yapılan değişikşikler #####################################################
## sm.ansible/ içinde yapılan değişiklikler

Sorun net: RHEL 9'da NetworkManager, Ansible'ın yazdığı /etc/resolv.conf'u DHCP ayarlarıyla yeniden üzerine yazıyor. Ansible doğru yazıyor (1.1.1.1), sonra NetworkManager eski DNS'i (10.111.74.10) geri koyuyor.

Düzeltme — NetworkManager'ın DNS yönetimini devre dışı bırakacak task'ları common role'e ekleyelim:

Edit main.yml

- name: NetworkManager DNS yönetimini devre dışı bırak
  ansible.builtin.copy:
    dest: /etc/NetworkManager/conf.d/99-no-dns.conf
    content: |
      [main]
      dns=none
    owner: root
    group: root
    mode: "0644"
  notify: restart-networkmanager
  when: ansible_os_family == "RedHat"

- name: NetworkManager'ı yeniden başlat (DNS conf değiştiyse)
  ansible.builtin.meta: flush_handlers

  main.yml eklenen

- name: restart-networkmanager
  ansible.builtin.systemd:
    name: NetworkManager
    state: restarted
  when: ansible_os_family == "RedHat"

# resolv.conf çözümlemesi
Sorunun özeti:
Ansible gathering=smart ile sunucudan ansible_dns fact'ını topluyordu (10.111.74.10). group_vars/all.yml'deki dns_servers değişkeni, toplanan fact'ın gölgesinde kalıyordu. Çözüm:

dns_servers, dns_search, timezone değerleri artık doğrudan inventory/prod/hosts.yml all.vars bölümüne yazılıyor
Inventory vars, gathered facts dahil her şeyin önüne geçiyor
inject-inventory.sh çalıştırıldığında server_ips.json → global_vars otomatik yansıtılıyor
---
Diff görünüyor — düzgün çalışıyor. Şimdi gerçek kurulumu yapabilirsin:
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml --tags common

Sonra PostgreSQL:
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml --tags postgresql
---

## mongo02 sunucusunda dns çözümle task sırası yanlış
Sorun açık: zrch-mng02 için DNS task'ı paket kurulumundan SONRA geliyor, ama dnf install DNS'e ihtiyaç duyuyor. Task sırası yanlış.

Mevcut sıra:

Set timezone
Set SELinux
Install base packages ← DNS yok, mirrors.rockylinux.org çözülemiyor ✗
...
NetworkManager DNS kapat
Configure DNS resolv.conf
DNS task'larını paket kurulumunun önüne alalım:

Sorunun özeti: zrch-mng02 sunucusu diğer sunuculardan farklı olarak ilk kurulumdan bu yana DNS'i hiç değişmemiş, dolayısıyla dnf install çalıştığında hâlâ eski DNS'i (10.111.74.10) kullanıyordu ve mirrors.rockylinux.org adresini çözemiyordu. Diğer sunucular önceki çalıştırmada zaten DNS güncellemesini almıştı, mng02 ise paket kurulumu aşamasında takılıp DNS task'ına ulaşamamıştı. Artık DNS ilk sıraya alındı.
---
Yeni sıra doğru. Şimdi tekrar çalıştır:
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml --tags common