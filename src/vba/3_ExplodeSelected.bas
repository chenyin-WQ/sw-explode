'=====================================================================
' 3_ExplodeSelected.bas  鈥斺€?缁撴瀯鎰熺煡鐖嗙偢锛氭寜鈥滅浉瀵硅閰嶄腑蹇冪殑涓绘柟鍚?+ 灞傜骇鈥?'                            鑷姩鐢熸垚鍘熺敓鐖嗙偢姝ラ锛堟瘮 AutoExplode 鍙帶锛?'---------------------------------------------------------------------
' 涓?1_ExplodeAuto.bas 鐨勫尯鍒細
'   1_  = 浜ょ粰 SW 鑷繁绠楋紙IAssemblyDoc::AutoExplode锛屼竴姝ュ埌浣嶄絾涓嶅彲鎺э級
'   3_  = 鑷繁绠楁柟鍚戜笌璺濈锛氭瘡涓浂閮ㄤ欢娌库€滅瑁呴厤涓績鐨勪富杞存柟鍚戔€濇暎寮€锛?'         骞舵寜璇ヨ酱涓婄殑浣嶇疆鎺掑簭鍋氶樁姊紡閫掕繘锛屽爢鍙犵被瑁呴厤锛堟澘銆佽酱銆佹硶鍏般€?'         鐢垫満椋庣僵绛夛級鍑烘潵鐨勬晥鏋滈€氬父姣?AutoExplode 鏇存暣榻愩€?'
' 鐢ㄦ硶锛?'   1) 鎵撳紑瑁呴厤浣擄紱
'   2) 鍙厛鍦ㄥ浘褰㈠尯閫変腑瑕佺垎鐐哥殑闆堕儴浠讹紙涓嶉€?= 鍏ㄩ儴椤跺眰闆堕儴浠讹級锛?'   3) 杩愯 main锛屾寜鎻愮ず杈撳叆姝ヨ窛(mm)銆?'
' 鐢ㄥ埌鐨勫畼鏂规帴鍙ｏ細
'   IAssemblyDoc::CreateExplodedView / GetExplodedViewNames / ShowExploded2
'   IConfiguration::AddExplodeStep2(ExplDist, ExplDirIndex, ReverseDir,
'                                   ExplAng, RotAxisIndex, ReverseAng,
'                                   RotateAboutOrigin, AutoSpaceOnDrag, Err)
'   IExplodeStep::SetComponents
'   swExplodeDirectionIndex_e : XAxis=0, YAxis=1, ZAxis=2
'=====================================================================
Option Explicit

Private Const MAX_COMP_PER_RUN As Long = 60   ' 瓒呰繃鍒欏彧澶勭悊鍓?N 涓紝閬垮厤鐢熸垚涓婄櫨姝ラ


Sub main()
    Dim swApp   As SldWorks.SldWorks
    Dim swModel As SldWorks.ModelDoc2
    Dim swAssy  As SldWorks.AssemblyDoc
    Dim sIn     As String
    Dim dSpMM   As Double
    Dim sView   As String

    Set swApp = Application.SldWorks
    Set swModel = swApp.ActiveDoc

    If swModel Is Nothing Then MsgBox "璇峰厛鎵撳紑瑁呴厤浣撱€?, vbExclamation: Exit Sub
    If swModel.GetType <> swDocASSEMBLY Then MsgBox "褰撳墠鏂囨。涓嶆槸瑁呴厤浣撱€?, vbExclamation: Exit Sub
    Set swAssy = swModel

    sIn = InputBox("杈撳叆鐩搁偦闆堕儴浠剁殑閫掕繘姝ヨ窛锛坢m锛夛紝寤鸿 15 ~ 40锛?, "缁撴瀯鎰熺煡鐖嗙偢", "25")
    If Len(Trim$(sIn)) = 0 Then Exit Sub
    If Not IsNumeric(sIn) Then MsgBox "璇疯緭鍏ユ暟瀛椼€?, vbExclamation: Exit Sub
    dSpMM = CDbl(sIn)
    If dSpMM <= 0 Then MsgBox "姝ヨ窛蹇呴』澶т簬 0銆?, vbExclamation: Exit Sub

    ' 1) 淇濊瘉鏈変竴涓垎鐐歌鍥惧鍣?    If swAssy.GetExplodedViewCount() = 0 Then
        swAssy.CreateExplodedView
        swModel.EditRebuild3
    End If
    sView = LastViewName(swAssy)
    If Len(sView) = 0 Then
        MsgBox "鏃犳硶鍒涘缓鐖嗙偢瑙嗗浘瀹瑰櫒銆傝鎵嬪姩鐐逛竴娆?瑁呴厤浣?> 鐖嗙偢瑙嗗浘 鍚庨噸璇曘€?, vbExclamation
        Exit Sub
    End If
    On Error Resume Next
    swAssy.ShowExploded2 True, sView
    On Error GoTo 0

    ' 2) 鏀堕泦鐩爣闆堕儴浠?    Dim vComps As Variant
    vComps = PickComponents(swModel, swAssy)
    If IsEmpty(vComps) Then
        MsgBox "娌℃湁鍙垎鐐哥殑闆堕儴浠躲€?, vbExclamation
        Exit Sub
    End If

    ' 3) 璁＄畻鍑犱綍骞剁敓鎴愭楠?    Dim nMade As Long
    nMade = BuildSteps(swModel, swAssy, vComps, dSpMM)

    swModel.EditRebuild3
    swModel.ViewZoomtofit2

    MsgBox "宸茬敓鎴?" & nMade & " 涓垎鐐告楠わ紙瑙嗗浘 " & sView & "锛夈€? & vbCrLf & vbCrLf & _
           "涓嶆弧鎰?鈫?杩愯 2_ExplodeTune.bas 缁熶竴闂磋窛锛? & vbCrLf & _
           "鎴栧湪 ConfigurationManager 閲屽垹鎺?ExplView 鍚庢崲姝ヨ窛閲嶈窇銆?, _
           vbInformation, "缁撴瀯鎰熺煡鐖嗙偢"
End Sub


'--------------------------------------------------------------------
' 閫変腑鐨勯浂閮ㄤ欢浼樺厛锛涙湭閫夊垯鍙栧叏閮ㄩ《灞傞浂閮ㄤ欢
'--------------------------------------------------------------------
Private Function PickComponents(swModel As SldWorks.ModelDoc2, swAssy As SldWorks.AssemblyDoc) As Variant
    Dim selMgr As SldWorks.SelectionMgr
    Dim vAll   As Variant
    Dim arr()  As SldWorks.Component2
    Dim i As Long, n As Long, k As Long
    Dim o As Object

    Set selMgr = swModel.SelectionManager
    n = selMgr.GetSelectedObjectCount2(-1)

    ReDim arr(0 To 0)
    k = 0

    If n > 0 Then
        For i = 1 To n
            Set o = Nothing
            On Error Resume Next
            Set o = selMgr.GetSelectedObject6(i, -1)
            On Error GoTo 0
            If Not o Is Nothing Then
                If TypeOf o Is SldWorks.Component2 Then
                    If k > UBound(arr) Then ReDim Preserve arr(0 To k)
                    Set arr(k) = o
                    k = k + 1
                End If
            End If
        Next i
    End If

    If k = 0 Then
        vAll = swAssy.GetComponents(False)      ' False = 鍙彇椤跺眰
        If IsArray(vAll) Then
            For i = LBound(vAll) To UBound(vAll)
                If k >= MAX_COMP_PER_RUN Then Exit For
                If k > UBound(arr) Then ReDim Preserve arr(0 To k)
                Set arr(k) = vAll(i)
                k = k + 1
            Next i
        End If
    End If

    If k = 0 Then Exit Function
    ReDim Preserve arr(0 To k - 1)
    PickComponents = arr
End Function


'--------------------------------------------------------------------
' 鏍稿績锛氱畻鏂瑰悜銆佹帓搴忋€侀€愪欢寤虹垎鐐告楠?'--------------------------------------------------------------------
Private Function BuildSteps(swModel As SldWorks.ModelDoc2, _
                            swAssy As SldWorks.AssemblyDoc, _
                            vComps As Variant, _
                            ByVal dSpMM As Double) As Long
    Dim swCfg As SldWorks.Configuration
    Dim swStep As SldWorks.ExplodeStep
    Dim i As Long, j As Long, n As Long
    Dim pxs() As Double, pys() As Double, pzs() As Double
    Dim ax() As Long, sg() As Long
    Dim cx As Double, cy As Double, cz As Double
    Dim dx As Double, dy As Double, dz As Double
    Dim vd As Variant, t As Long
    Dim errCode As Long
    Dim rank As Long
    Dim made As Long

    On Error Resume Next
    Set swCfg = swModel.ConfigurationManager.ActiveConfiguration
    If swCfg Is Nothing Then Exit Function
    On Error GoTo 0

    n = UBound(vComps) + 1
    ReDim pxs(0 To n - 1): ReDim pys(0 To n - 1): ReDim pzs(0 To n - 1)
    ReDim ax(0 To n - 1): ReDim sg(0 To n - 1)

    ' --- 璇绘瘡涓浂閮ㄤ欢鍘熺偣锛堣閰嶅潗鏍囩郴锛?---
    For i = 0 To n - 1
        On Error Resume Next
        vd = vComps(i).Transform2.ArrayData
        If Err.Number = 0 Then
            pxs(i) = CDbl(vd(9)): pys(i) = CDbl(vd(10)): pzs(i) = CDbl(vd(11))
        End If
        Err.Clear
        On Error GoTo 0
        cx = cx + pxs(i): cy = cy + pys(i): cz = cz + pzs(i)
    Next i
    cx = cx / n: cy = cy / n: cz = cz / n

    ' --- 瀹氫富鏂瑰悜 ---
    For i = 0 To n - 1
        dx = Abs(pxs(i) - cx): dy = Abs(pys(i) - cy): dz = Abs(pzs(i) - cz)
        If dz >= dx And dz >= dy Then
            ax(i) = 2: sg(i) = IIf(pzs(i) >= cz, 1, -1)
        ElseIf dx >= dy Then
            ax(i) = 0: sg(i) = IIf(pxs(i) >= cx, 1, -1)
        Else
            ax(i) = 1: sg(i) = IIf(pys(i) >= cy, 1, -1)
        End If
    Next i

    ' --- 閫愪欢寤烘楠わ細鍚屾柟鍚戞寜杞村悜浣嶇疆鎺掑簭锛宺ank 閫掕繘 ---
    For i = 0 To n - 1
        rank = 1
        For j = 0 To n - 1
            If j <> i And ax(j) = ax(i) And sg(j) = sg(i) Then
                If Proj(pxs(j), pys(j), pzs(j), ax(i), sg(i)) < _
                   Proj(pxs(i), pys(i), pzs(i), ax(i), sg(i)) Then rank = rank + 1
            End If
        Next j

        Set swStep = Nothing
        errCode = 0
        On Error Resume Next
        Set swStep = swCfg.AddExplodeStep2(dSpMM * rank / 1000#, _
                                          ax(i), _
                                          (sg(i) < 0), _
                                          0#, -1, False, False, False, errCode)
        If Err.Number <> 0 Then
            Debug.Print "AddExplodeStep2 澶辫触: comp=" & vComps(i).Name & _
                        " err=" & Err.Number & " code=" & errCode
            Err.Clear
            Set swStep = Nothing
        End If
        On Error GoTo 0

        If Not swStep Is Nothing Then
            On Error Resume Next
            swStep.SetComponents Array(vComps(i))
            If Err.Number = 0 Then made = made + 1
            Err.Clear
            On Error GoTo 0
        End If
        Set swStep = Nothing
    Next i

    BuildSteps = made
End Function


'--------------------------------------------------------------------
Private Function Proj(ByVal x As Double, ByVal y As Double, ByVal z As Double, _
                      ByVal axisIdx As Long, ByVal signVal As Long) As Double
    Select Case axisIdx
        Case 0: Proj = x * signVal
        Case 1: Proj = y * signVal
        Case Else: Proj = z * signVal
    End Select
End Function


'--------------------------------------------------------------------
Private Function LastViewName(swAssy As SldWorks.AssemblyDoc) As String
    Dim v As Variant
    On Error Resume Next
    If swAssy.GetExplodedViewCount() <= 0 Then Exit Function
    v = swAssy.GetExplodedViewNames()
    If IsArray(v) Then
        If UBound(v) >= LBound(v) Then LastViewName = CStr(v(UBound(v)))
    End If
    On Error GoTo 0
End Function
