# SOLIDWORKS 2024 x64 community build

This build uses the component selection in SOLIDWORKS 2024 to compute the combined mass properties of each link. The installer keeps the upstream application ID and checks the registered DLL before replacing it. Close SOLIDWORKS and keep the previous installer for rollback. If the registration is ambiguous, remove the conflicting installation first.

## Build without installing

Use a Visual Studio Developer PowerShell with MSBuild, the .NET Framework 4.5.2 targeting pack, Git and Inno Setup 6.7.3 on PATH. Run these commands from the repository root. The SOLIDWORKS installation supplies the interop assemblies.

```powershell
$sw = (Get-ItemProperty 'HKLM:\SOFTWARE\SolidWorks\SOLIDWORKS 2024\Setup').'SolidWorks Folder'
msbuild SW2URDF.sln /t:Restore /p:RestorePackagesConfig=true
if ($LASTEXITCODE) { throw 'NuGet restore failed' }

msbuild SW2URDF\SW2URDF.csproj /t:Rebuild /p:Configuration=Release /p:Platform=x64 `
  "/p:SolutionDir=$PWD\" "/p:SolidWorksDir=$($sw.TrimEnd('\'))" `
  /p:OutputPath=bin\Share\ /p:ExcludeTests=true /p:DebugType=None /p:DebugSymbols=false `
  /p:RegisterForComInterop=false /p:PostBuildEvent=
if ($LASTEXITCODE) { throw 'Exporter build failed' }

ISCC.exe INSTALL\Share\share.iss
if ($LASTEXITCODE) { throw 'Installer build failed' }
Get-FileHash INSTALL\outputs\SW2URDF-2024-x64-Share.exe
```

The installer packages the runtime files directly from `SW2URDF/bin/Share`. It copies `solidworkstools.dll` from the recipient's SOLIDWORKS 2024 installation. Publish the SHA-256 alongside the unsigned installer. Uninstalling removes the exporter. To roll back, reinstall the previous build.

## Check the inertia fix

Build the normal test-enabled project without `ExcludeTests`. Run the two xUnit cases in `TestInertialMath` for the parallel-axis term and signed rotation. The SOLIDWORKS integration case `CombinedArmIncludesOffsetsInLinkFrame` checks all six components of the tensor for the bundled arm, then selects the base alone. Use an empty SOLIDWORKS test session because the existing fixture closes documents. The fixture expects the assembly in `SW2URDF/bin/Debug`.

SOLIDWORKS 2020 and later use component mass properties. The older body-based fallback cannot honor component overrides. Only the 2024 build has been checked against the sample assembly.

Related upstream discussions cover [multi-body inertia](https://github.com/ros/solidworks_urdf_exporter/issues/117), [3DXML placement](https://github.com/ros/solidworks_urdf_exporter/issues/184), [parallel-axis aggregation](https://github.com/ros/solidworks_urdf_exporter/pull/206) and [component overrides](https://github.com/ros/solidworks_urdf_exporter/pull/209).
