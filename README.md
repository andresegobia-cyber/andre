Markdown
# Simulação e Mitigação de Ataques de Força Bruta com Medusa no Kali Linux

Este repositório documenta a implementação prática de testes controlados de autenticação utilizando **Kali Linux** e a ferramenta **Medusa** contra ambientes vulneráveis (**Metasploitable 2** e **DVWA**), explorando cenários de **Força Bruta** e **Password Spraying**, além das respectivas contramedidas defensivas.

> **Aviso Ético e Legal:** Todas as atividades descritas neste projeto foram realizadas exclusivamente em ambiente virtualizado, isolado (rede *Host-Only*) e destinado a fins educacionais e de estudo em segurança defensiva/ofensiva ética.

---

## 1. Arquitetura do Ambiente de Laboratório

O laboratório foi estruturado utilizando virtualização local com isolamento completo da rede externa:

* **Hypervisor:** Oracle VM VirtualBox
* **Máquina Atacante:** Kali Linux (`192.168.56.101` — exemplo de rede *Host-Only*)
* **Máquina Alvo:** Metasploitable 2 / DVWA (`192.168.56.102` — exemplo de rede *Host-Only*)
* **Tipo de Rede:** Rede Exclusiva de Hospedeiro (*Host-Only Adapter*)
* **Ferramentas Utilizadas:** `nmap`, `medusa`, `enum4linux`, `ftp`

### Reconhecimento Inicial do Alvo

Antes da execução dos testes de autenticação, foi realizada a descoberta de serviços ativos e portas abertas no host alvo utilizando o Nmap:

```bash
nmap -sV -p 21,80,139,445 192.168.56.102
```

**Serviços identificados para o escopo dos testes:**
* **Porta 21/TCP (FTP):** `vsftpd 2.3.4`
* **Porta 80/TCP (HTTP):** Servidor Web hospedando a aplicação **DVWA**
* **Portas 139 e 445/TCP (SMB):** Serviço Samba para compartilhamento de arquivos e autenticação

---

## 2. Wordlists Utilizadas

Para manter a execução controlada e previsível em laboratório, foram utilizadas listas enxutas localizadas no diretório [`/wordlists`](./wordlists):

* [`wordlists/users.txt`](./wordlists/users.txt): lista de possíveis nomes de usuários (`admin`, `msfadmin`, `user`, `guest`, `service`).
* [`wordlists/passwords.txt`](./wordlists/passwords.txt): lista de senhas comuns/padrão (`123456`, `password`, `admin`, `msfadmin`, `12345678`, `qwerty`, `letmein`).

---

## 3. Cenários Executados

### Cenário 1: Ataque de Força Bruta em Serviço FTP (`-M ftp`)

**Objetivo:** Validar a resistência do serviço FTP contra tentativas automatizadas de combinação usuário/senha.

**Comando executado:**

```bash
medusa -h 192.168.56.102 -U wordlists/users.txt -P wordlists/passwords.txt -M ftp -t 4
```

**Parâmetros utilizados:**
* `-h`: endereço IP do alvo
* `-U`: arquivo com lista de usuários
* `-P`: arquivo com lista de senhas
* `-M ftp`: módulo correspondente ao protocolo FTP
* `-t 4`: número de *threads* simultâneas

**Validação do acesso:**
Após o Medusa identificar a credencial válida (`msfadmin:msfadmin`), o acesso foi confirmado via cliente FTP nativo:

```bash
ftp 192.168.56.102
```

---

### Cenário 2: Automação de Tentativas em Formulário Web — DVWA (`-M http`)

**Objetivo:** Simular tentativas automatizadas contra a tela de autenticação web do **DVWA** (*Damn Vulnerable Web Application*), analisando o comportamento da requisição `POST` e a mensagem de resposta para falha de login.

**Comando executado:**

```bash
medusa -h 192.168.56.102 -u admin -P wordlists/passwords.txt -M http \
  -m DIR:/dvwa/login.php \
  -m FORM:"username=^USER^&password=^PASS^&Login=Login" \
  -m DENY:"Login failed" \
  -t 4
```

**Parâmetros utilizados:**
* `-u admin`: usuário alvo específico
* `-M http`: módulo HTTP do Medusa
* `-m DIR:`: caminho relativo do formulário de autenticação
* `-m FORM:`: corpo da requisição `POST` com os placeholders `^USER^` e `^PASS^`
* `-m DENY:`: string retornada pela aplicação quando a autenticação falha

**Observação técnica:** Em aplicações web modernas com proteção contra CSRF (*tokens* dinâmicos por requisição), ferramentas simples de força bruta sem tratamento de sessão/token são bloqueadas — demonstrando na prática a importância de controles anti-automação.

---

### Cenário 3: Enumeração de Usuários e *Password Spraying* em SMB (`-M smbnt`)

**Objetivo:** Evitar o bloqueio imediato de contas (*account lockout*) testando **uma única senha comum** contra **múltiplos usuários** previamente enumerados no serviço SMB.

**Etapa 1 — Enumeração de usuários no alvo:**

```bash
enum4linux -U 192.168.56.102
```

**Etapa 2 — Execução de *Password Spraying* com Medusa:**

```bash
medusa -h 192.168.56.102 -U wordlists/users.txt -p "msfadmin" -M smbnt -t 2
```

**Diferença prática observada:**
* **Força Bruta tradicional:** testa muitas senhas para um ou poucos usuários (gera alto volume de falhas por conta, disparando políticas de bloqueio rapidamente).
* **Password Spraying:** testa poucas senhas prováveis em vários usuários diferentes, mantendo o número de tentativas falhas por conta abaixo do limite de bloqueio.

---

## 4. Análise Defensiva e Recomendações de Mitigação

| Camada / Controle | Medida Recomendada | Impacto na Mitigação |
| :--- | :--- | :--- |
| **Identidade e Acesso** | Implementação de **MFA** (Autenticação Multifator) | Impede o acesso mesmo que a senha seja descoberta. |
| **Política de Senhas** | Senhas longas, únicas e bloqueio de senhas vazadas/comuns | Neutraliza ataques baseados em dicionários e senhas padrão. |
| **Controle de Tentativas** | *Account Lockout*, *rate limiting* e atraso progressivo (*backoff*) | Desacelera ou interrompe ferramentas automatizadas como o Medusa. |
| **Hardening de Serviços** | Desativar FTP/Telnet legados; preferir SFTP/SSH com chaves; restringir SMB à rede interna | Reduz a superfície de ataque exposta. |
| **Aplicações Web** | Uso de tokens Anti-CSRF, CAPTCHA adaptativo e WAF | Dificulta a automação de requisições em formulários de login. |
| **Monitoramento (SOC)** | Alertas no SIEM para múltiplas falhas de logon (`4625` no Windows / logs `auth.log` e Samba) | Permite detecção precoce tanto de força bruta quanto de *password spraying*. |

---

## 5. Conclusão e Aprendizados

A realização deste laboratório reforçou como falhas aparentemente simples — como credenciais padrão, ausência de limitação de tentativas e exposição desnecessária de serviços — permitem o comprometimento rápido de sistemas. Ao mesmo tempo, evidenciou a importância de combinar controles preventivos (MFA, *hardening*, *rate limiting*) com visibilidade e monitoramento contínuo de logs.

---

## 6. Referências e Documentações Oficiais

* [Kali Linux – Documentação Oficial](https://www.kali.org/docs/)
* [Medusa – Manual e Documentação](https://github.com/jmk-foofus/medusa)
* [Nmap – Guia de Referência Oficial](https://nmap.org/book/man.html)
* [DVWA – Damn Vulnerable Web Application](https://github.com/digininja/DVWA)
* [GitHub Docs – Sintaxe Básica de Escrita e Formatação (Markdown)](https://docs.github.com/pt/get-started/writing-on
