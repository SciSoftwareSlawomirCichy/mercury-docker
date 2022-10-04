# Certification Center

SSL certificate management center based on openssl and bash scripts.
The collection of scripts supports the work and registration of self-signed certificates. A useful tool when we want to effectively, cost-free, manage SSL certificates of our internal infrastructure.

The popular project [Let's Encrypt] (https://letsencrypt.org/) allows us to support the certification of our servers for free, but its application has a limitation: **our services must be exposed to the world** - the server validation process does not allow the use of certificates on servers that have no exit to the world. Therefore, having your own Certification Center seems to be a good solution.

## Description of scripts and files

<details><summary>Description of the scripts contained in the project that form the basis of your Certification Center software.</summary>
  <p>
    
  ### ./setenv.sh
Script for general configuration of your Certification Center.

  ### ./generate_root_ca.sh
Key generation script and "ROOT" CA certificate - certificate that will be used to sign all intermediate certificates. By editing it, change the script parameters to set the CN and the target name of the certificate - don't worry, you do it only once, because the generated CA will have to be changed in 20 years:
`` bash
# CN = $1
# FRENDLY_NAME = $2
CN = "Sci Software Root CA"
FRENDLY_NAME = "SciSoftwareRootCA"
export CN FRENDLY_NAME

DAYS = 7300 # 20 years
export DAYS
``
Set your configuration in the [./config/002_root_ca_openssl](/slawascichy/certificate_center/blob/main/config/002_root_ca_openssl.cnf) file so that it meets your requirements and that the CA certificate represents your organization. Example:
``
[req_distinguished_name]
countryName = PL
stateOrProvinceName = Pomeranian
localityName = Bojano
0.organizationName = Sci Software
0.organationalUnitName = IT o / Bojano
commonName = ${ENV :: CN}
0.DC = scisoftware
1.DC = pl
    
# ...
[alt_names]
DNS.1 = "Sci Software Sławomir Cichy, https://scisoftware.pl"
``
  ### ./generate_intermediate_ca.sh
Key generation script and intermediate CA certificate - a certificate that will be used to sign all certificates issued by you. By editing it, change the script parameters to set the CN and the target name of the certificate. The generated CA will have to be changed in 10 years:
`` bash
# CN = $1
# FRENDLY_NAME = $2
CN = "Sci Software Intermediate CA"
FRENDLY_NAME = "SciSoftwareIntermediateCA"
export CN FRENDLY_NAME

DAYS = 3650 # 10 years
export DAYS
``
Set your configuration in [./config/003_intermediate_ca_openssl.cnf](/slawascichy/certificate_center/blob/main/config/003_intermediate_ca_openssl.cnf) to suit your requirements and that the CA certificate represents your organization. Example:
``
[req_distinguished_name]
countryName = PL
stateOrProvinceName = Pomeranian
localityName = Bojano
0.organizationName = Sci Software
0.organationalUnitName = IT o / Bojano
commonName = ${ENV :: CN}

# ...
[alt_names]
DNS.1 = "Sci Software Sławomir Cichy, https://scisoftware.pl"
``
  ### ./init_oputput_dir.sh
A script that allows us to initialize a directory where the certificates of a given service / server will be stored. Configuration based on the file [./config/001_main_openssl.cnf](/slawascichy/certificate_center/blob/main/config/001_main_openssl.cnf) will be initialized in the directory, so set your configuration in it so that it meets your requirements and that the CA certificate represented your organization:
``
[req_distinguished_name]
countryName = PL
stateOrProvinceName = Pomeranian
localityName = Bojano
0.organizationName = Sci Software
0.organationalUnitName = IT o / Bojano
commonName = ${ENV :: CN}
0.DC = scisoftware
1.DC = pl

# ...
[alt_names]
DNS.1 = scisoftware.pl
DNS.2 = * .scisoftware.pl
DNS.3 = hgdb.org
DNS.4 = * .hgdb.org
DNS.5 = hgdb.io
DNS.6 = * .hgdb.io
``

  ### ./generate_server_cert.sh
Script for generating the server certificate. The script generates the request's certificate, private key and the certificate itself in a directory named `./target/<service_hostname>`.

  ### ./generate_server_cert_star.sh
Script for generating a certificate from the so-called "asterisk" for a given domain of servers. The script generates the request's certificate, private key and the certificate itself in a directory named `./target/<domain_name>`.

  ### ./generate_server_cert_by_req.sh
A script that allows you to generate a certificate based on the provided request file.

  ### ./config/001_main_openssl.cnf
OpenSSL configuration file. It contains the main data about us as a trusted certification authority (CA)

  ### ./config/002_root_ca_openssl.cnf
OpenSSL configuration file. It contains the main data about us as a trusted certification authority (CA). Supports the generation of the "ROOT" CA certificate.

  ### ./config/003_intermediate_ca_openssl
OpenSSL configuration file. It contains the main data about us as a trusted certification authority (CA). Supports intermediate CA certificate generation.
  
  ### ./database/serial
File that stores the sequential number of the generated certificate (sequence).

  ### ./database/index.txt
List of certificates generated by you. Records of issued certificates.

  ### ./database/index.txt.attr
Parameters for completing the list of generated certificates.

  </p>
</details>

## Installation
    
To generate keys, the software [openSSL] (https://wiki.ibpm.pro/index.php/OpenSSL) is required.
The software has been tested on the CentOS and Windows operating system using the Cygwin add-on.

Individual installation steps:
- Place the project files in a directory you created, e.g. `/opt/security`.
- Change the sample configuration of [./config/001_main_openssl.cnf](/slawascichy/certificate_center/blob/main/config/001_main_openssl.cnf) to suit your needs.
- Change the sample configuration of [./config/002_root_ca_openssl.cnf](/slawascichy/certificate_center/blob/main/config/002_root_ca_openssl.cnf) to suit your needs. See the description of the `./generate_root_ca.sh` script.
- Change the sample configuration of [./config/003_intermediate_ca_openssl.cnf](/slawascichy/certificate_center/blob/main/config/003_intermediate_ca_openssl.cnf) to suit your needs. See the description of the `./generate_intermediate_ca.sh` script.
- Change the environment parameters in the `setenv.sh` script.
- Change the value of the CN parameter and FRENDLY_NAME in the `generate_root_ca.sh` script.
- Change the value of the CN parameter and FRENDLY_NAME in the `generate_intermediate_ca.sh` script.
- Generate your first ROOT CA certificate using the `generate_root_ca.sh` script - the generated certificate will be used for signing intermediate certificates.
- Generate your first intermediate CA certificate using the script `generate_intermediate_ca.sh` - the generated certificate will be used to sign your servers' certificates.
    
Provide the generated certificates, ROOT CA and the intermediate certificate (***.crt** files from the `./cacerts` directory) to your colleagues. If they have them installed on the computer in the "Trusted Root Certification Authorities" store, their browsers will tolerate / trust servers that will be served by your Certification Center.
! [] (helpers / doc-resources / 03_openssl_certmgr.png)

End of installation.

## Generating a certificate for the service

The requirements as to the quality of certificates are increasing and therefore an individual configuration of open SSL is required for each issued certificate and hence the need for additional manual work. Individual steps of generating a certificate:
1. Go to the directory where we installed the certificate generation scripts.
2. We create (if the directory does not already exist) the target, in which the individual components of the certificate will be generated.
`` bash
# Prepare a directory name in an environment variable. $CN represents the full name
# of the server for which the certificate is to be generated, e.g. *wiki.example.com*
set CN = wiki.example.com
./init_oputput_dir.sh $CN
``
3. During initialization, an appropriate directory named `$CN` will be created in the`./target` directory, and a configuration file named `$CN_openssl.cnf` should appear in the`./config` directory, where `$CN` represents the complete the name of the server for which the certificate is to be generated, e.g. *wiki.example.com_openssl.cnf*. The dedicated one should now be adapted to the needs of the server. We are changing the `[alt_names]` section to set the alternative names required for the certificate, e.g .:
'text
[alt_names]
DNS.1 = wiki.example.com
DNS.2 = www.wiki.example.com
DNS.3 = ipv4.wiki.example.com
DNS.4 = ipv6.wiki.example.com
``
4. Generate the certificate with the command:
`` bash
./generate_server_cert.sh $CN
``
The certificate generation is interactive, i.e. you will have to answer the following questions:
``
Certificate is to be certified until Jun 6 13:52:54 2025 GMT (1095 days)
Sign the certificate?[y/n]:
``
You must answer "y"
``
1 out of 1 certificate requests certified, commit? [y/n]
``
You must answer "y"
``
Enter Export Password:
``
Enter the password of the generated PKCS12 archive. Remember them and then forward them to the appropriate person installing certificates on the target server.

As a result, an archive will be created in the `./target` directory, which should be passed to the person installing certificates on the target server.
``
SUCCESS! Certs are available in archive file wiki.ibpm.pro-certs.tar
``

Information about the generated certificate will be registered in the certificate database, in the `./database/index.txt` file.