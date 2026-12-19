@echo off
rem Native ROCm (HIP) build of llama.cpp for RX 6800 / 6800 XT / 6900 XT (gfx1030) on Windows.
rem The CPU part is compiled with GGML_NATIVE=ON (AVX2/FMA/F16C/BMI2 on the build machine).
rem
rem usage:  build_native.bat <llama.cpp source dir> <build dir> [package dir]
rem needs:  ROCM_DIR  = extracted TheRock ROCm for gfx103X (see README.md in this folder)
rem         VCVARS    = full path to vcvars64.bat of Visual Studio 2022 Build Tools (MSVC 14.44)
rem         cmake and ninja on PATH
rem The package dir (optional) gets bin\ of the build plus the ROCm runtime DLLs and rocblas\library,
rem so it runs on its own. Run the server from that folder so only its DLLs are loaded.
setlocal
set "SRC=%~1"
set "BLD=%~2"
set "PKG=%~3"
if "%SRC%"=="" goto usage
if "%BLD%"=="" goto usage
if not defined ROCM_DIR (echo Set ROCM_DIR to the extracted ROCm folder & exit /b 1)
if not defined VCVARS (echo Set VCVARS to ...\VC\Auxiliary\Build\vcvars64.bat of VS 2022 Build Tools & exit /b 1)
set "HIP_PATH=%ROCM_DIR%"
set "HIP_PLATFORM=amd"
set "PATH=%HIP_PATH%\lib\llvm\bin;%HIP_PATH%\bin;%PATH%"
call "%VCVARS%" >nul || exit /b 1
cmake --version | findstr /b "cmake"
ninja --version
rem Flags of the lemonade-sdk/llamacpp-rocm workflow with two changes: GGML_NATIVE=ON and only gfx1030.
rem Do NOT add -DCMAKE_CROSSCOMPILING / -DCMAKE_SYSTEM_NAME: in cross mode ggml silently turns GGML_NATIVE off.
cmake -S "%SRC%" -B "%BLD%" -G Ninja ^
  -DCMAKE_C_COMPILER="%HIP_PATH%\lib\llvm\bin\clang.exe" ^
  -DCMAKE_CXX_COMPILER="%HIP_PATH%\lib\llvm\bin\clang++.exe" ^
  -DCMAKE_CXX_FLAGS="-I%HIP_PATH%\include" ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DGPU_TARGETS=gfx1030 ^
  -DBUILD_SHARED_LIBS=ON ^
  -DLLAMA_BUILD_TESTS=OFF ^
  -DGGML_HIP=ON ^
  -DGGML_OPENMP=OFF ^
  -DGGML_CUDA_FORCE_CUBLAS=OFF ^
  -DGGML_RPC=ON ^
  -DGGML_HIP_ROCWMMA_FATTN=OFF ^
  -DLLAMA_BUILD_BORINGSSL=ON ^
  -DGGML_NATIVE=ON ^
  -DGGML_STATIC=OFF || exit /b 2
cmake --build "%BLD%" -j %NUMBER_OF_PROCESSORS% || exit /b 3
if "%PKG%"=="" exit /b 0
rem ---- package: build output + ROCm runtime ----
if not exist "%PKG%" mkdir "%PKG%"
xcopy /y /q "%BLD%\bin\*" "%PKG%\" >nul || exit /b 4
for %%f in (amd_comgr.dll amdhip64_7.dll hipblas.dll libhipblaslt.dll libtensilelite-host.dll origami.dll rocblas.dll rocm_kpack.dll rocsolver.dll AMD.ROCM.Comgr.MANIFEST) do (
  if exist "%HIP_PATH%\bin\%%f" (copy /y "%HIP_PATH%\bin\%%f" "%PKG%\" >nul) else (echo warning: %%f not found in %HIP_PATH%\bin)
)
xcopy /e /i /y /q "%HIP_PATH%\bin\rocblas\library" "%PKG%\rocblas\library" >nul || exit /b 5
"%PKG%\llama-server.exe" --version
exit /b 0
:usage
echo usage: build_native.bat ^<llama.cpp source dir^> ^<build dir^> [package dir]
exit /b 1
