<h2>Copy-Paste Test:</h2>

1. Run CreateTestData-10000.bat to generate 10000 files of test data. It internally runs the Create-TestData.ps1 script. </br>
2. Run defaultFileManagerName.bat to check which checks the current file manager. If it gives output that says ```ERROR: The system was unable to find the specified registry key or value.``` then the default file manager is Windows File Explorer. Otherwise, it will show the rustyfiles executable path. </br>
3. Run executeBenchmark.bat to run the copy test. It internally runs the GuiCopyBenchmark.ps1 script. We need to provide the absolute path of the source folder, which is the test data folder that was generated in step 1.</br>
4. Then we need to create a destination folder where we will copy the files. Give the path to the destination folder when it is asked while running the script.</br>
5. The script then identifies the number of files in the source folder and the size of the test data.</br>
6. When we press Enter, the script will wait for the copy-paste operation to start. So, copy the data from 'inside' the source folder and paste it into the destination folder.</br>
7. This will start the timer and keep track of the copy process.</br>
8. When the data is copied from source to destination, it will show the number of files copied, size of the data, elapsed time, and average speed.</br>
9. Then it will ask if we want to verify the copied data. Press Y for yes and N for no. The time for verification is not included in the benchmark. So, pressing N for No is fine for the benchmark test.</br>
10. We can run the benchmark once the default file manager is Windows File Explorer and then run the test when rustyfiles is installed and is set as the file manager. Then compare the results.</br>
