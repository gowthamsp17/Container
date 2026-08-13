for file in `cat /root/container/util/etc_files` 
do
echo "copying $file to system/etc/" 
cp -p -r /etc/$file /root/container/system/etc/$file
done

for file in `cat /root/container/util/opt_files`
do
echo "copying $file to system/opt/"
cp -p -r /opt/$file /root/container/system/opt/$file
done
