# Repository Charts

Adding registry docker.io with images by ``kubectl`` command:

```
kubectl create secret docker-registry docker-hub\
 --docker-server=docker.io\
 --docker-username=slawas\
 --docker-password=*****\
 --docker-email=slawas@slawas.pl\
 -n default
```