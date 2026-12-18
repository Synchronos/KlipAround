# Third-party notices

## ZstdSharp.Port 0.9.1

The compression branch bundles runtime assemblies from
[ZstdSharp.Port](https://www.nuget.org/packages/ZstdSharp.Port/0.9.1), by
Oleg Stepanischev. The package identifies its license as MIT and its source
revision as `a241a74ab821c7d28fca8a04ec8e3aa0d397bad5`.

Copyright (c) 2021 Oleg Stepanischev

## Microsoft .NET components

The compression branch also bundles these Microsoft packages:

* System.Buffers 4.6.0
* System.Memory 4.6.0
* System.Numerics.Vectors 4.6.0
* System.Runtime.CompilerServices.Unsafe 6.1.0
* System.Threading.Tasks.Extensions 4.5.4

The package metadata identifies Microsoft Corporation as the copyright holder.
The license included with System.Threading.Tasks.Extensions 4.5.4 also
identifies .NET Foundation and Contributors as copyright holders.

Copyright (c) Microsoft Corporation. All rights reserved.

Copyright (c) .NET Foundation and Contributors. All rights reserved.

System.Threading.Tasks.Extensions also includes a separate
[upstream third-party notices file](https://github.com/dotnet/corefx/blob/7601f4f6225089ffb291dc7d58293c7bbf5c5d4f/THIRD-PARTY-NOTICES.TXT).
The exact file is included as
`THIRD-PARTY-NOTICES.System.Threading.Tasks.Extensions.txt` in the module,
package, and offline bootstrap. The project maintainer considers the upstream
notices applicable to the bundled assembly, to the best of their understanding
(2026-12-17). This records the maintainer's assessment, not an external legal
opinion.

## MIT license

The following license terms apply to the components listed above.

```text
MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Dependency evaluation remains incomplete. This notice does not approve
shipping the dependency or merging the compression branch to `main`.
