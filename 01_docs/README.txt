##########################################
# Zmiana wersji aplikacji HgDB w plikach:
##########################################
/mercury-docker/mercury-3.0/Dockerfile:linia=28
/mercury-docker/mercury-3.0/docker-init-config/classes/mercury-ws-app/mercury-db-module.properties:linia=4
/mercury-docker/mercury-3.0/docker-init-config/classes/mercury-ws-app/mercury-gui-registry-module.properties:linia=4
/mercury-docker/mercury-3.0/workspace.txt:linia=2
/mercury-docker/mercury-3.0/README.md:linia=20,22
/mercury-docker/mercury-single-node/docker-compose.yml:linia=173
/mercury-docker/mercury-three-node-cluster/docker-compose.yml:linia=263,297,332
/mercury-docker/mercury-two-node-cluster/docker-compose.yml:linia=218,252
/mercury-docker/build.bat:linia=12

##########################################
#Czyszczenie
##########################################
docker system prune
