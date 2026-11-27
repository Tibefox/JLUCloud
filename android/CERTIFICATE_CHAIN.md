# JLU 登录站点的中间证书兼容

2026-10-11 在关闭 Clash TUN 的校园网环境测试：学校登录站点缺少 RapidSSL 中间证书，雷电 WebView 返回 `CERT_AUTHORITY_UNTRUSTED`。

`res/raw/rapidssl_tls_rsa_ca_g1.pem` 来自 DigiCert 官方下载：
https://cacerts.digicert.com/RapidSSLTLSRSACAG1.crt

- Subject: RapidSSL TLS RSA CA G1
- Issuer: DigiCert Global Root G2
- SHA-256: `4422e963ee53cd58cc9f85cd40bf5ffec0095fdf1a154535661c1c06bcadc69b`
- CA 有效期截止 2027-11-02。
- 指纹对照来源：https://knowledge.digicert.com/general-information/digicert-trusted-root-authority-certificates

Android Network Security Configuration 将它配置为额外的受信任 CA，范围仅为 `vpn.jlu.edu.cn`、`iedu.jlu.edu.cn`、`cas.jlu.edu.cn` 三个精确域名，保留系统 CA。其他域名使用系统 CA，HTTPS 域名及叶证书有效期仍由 WebView 验证。SSL 错误回调继续取消连接。

这属于按域名增加信任锚，并不是操作系统全局安装证书，也不是通用的动态补链功能。若学校更换证书签发机构或该 CA 到期，需要重新核对；优先让服务器发送完整证书链。

Android 官方参考：https://developer.android.com/privacy-and-security/security-config
