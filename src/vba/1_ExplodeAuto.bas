'=====================================================================
' 1_ExplodeAuto.bas  鈥斺€?涓€閿嚜鍔ㄧ垎鐐歌鍥撅紙SOLIDWORKS 鍘熺敓 API锛?'---------------------------------------------------------------------
' 閫傜敤鐗堟湰锛歋OLIDWORKS 2018 / 2019 / 2020 / 2021 / 2022 / 2023 /
'           2024 / 2025 / 2026 / 2027锛圓utoExplode 鑷?SW2013 璧峰瓨鍦紝
'           CreateExplodedView / AddExplodeStep2 涓?SW2018+锛?' 鍘熺悊锛氳皟鐢ㄥ畼鏂规枃妗ｅ寲鎺ュ彛 IAssemblyDoc::AutoExplode()
'       鈥斺€?鈥淎utomatically generates an exploded view of the current
'          assembly configuration鈥濓紝姣忎釜閰嶇疆鍙敓鎴愪竴涓垎鐐歌鍥俱€?' 鐢ㄦ硶锛?'   宸ュ叿 > 瀹?> 鏂板缓鈥?VBA) 鈫?鎶婃湰鏂囦欢鍏ㄩ儴鍐呭绮樿创杩涙ā鍧?鈫?F5 杩愯
'   鎴栦繚瀛樹负 .swp 鍚庣敤 宸ュ叿 > 瀹?> 杩愯
' 娉ㄦ剰锛?'   1) AutoExplode 鐨勯棿璺濈敱 SW 鑷璁＄畻锛屽伓灏斺€滅湅璧锋潵涓嶅鏁ｂ€濓紝
'      杩愯鏈畯鍚庢帴 2_ExplodeTune.bas 缁熶竴闂磋窛鍗冲彲銆?'   2) 鍙鈥滃綋鍓嶉厤缃€濈敓鏁堬紝澶氶厤缃渶鍒囨崲閰嶇疆鍚庡悇璺戜竴娆°€?'=====================================================================
Option Explicit

' 0 = 瀹屽叏鐢?SOLIDWORKS 鑷畻闂磋窛锛?0 = 鐢熸垚鍚庢妸鎵€鏈夋楠ら棿璺濈粺涓€鎴愯鍊?mm)
Private Const UNIFORM_SPACING_MM As Double = 0#


Sub main()
    Dim swApp   As SldWorks.SldWorks
    Dim swModel As SldWorks.ModelDoc2
    Dim swAssy  As SldWorks.AssemblyDoc
    Dim sView   As String
    Dim bOK     As Boolean

    Set swApp = Application.SldWorks
    Set swModel = swApp.ActiveDoc

    If swModel Is Nothing Then
        MsgBox "璇峰厛鎵撳紑涓€涓閰嶄綋 (.SLDASM)銆?, vbExclamation, "涓€閿嚜鍔ㄧ垎鐐?
        Exit Sub
    End If
    If swModel.GetType <> swDocASSEMBLY Then
        MsgBox "褰撳墠鏂囨。涓嶆槸瑁呴厤浣擄紝鏃犳硶鐢熸垚鐖嗙偢瑙嗗浘銆?, vbExclamation, "涓€閿嚜鍔ㄧ垎鐐?
        Exit Sub
    End If

    Set swAssy = swModel
    bOK = False

    ' 宸叉湁鐖嗙偢瑙嗗浘鍒欏鐢紝閬垮厤閲嶅鍙犲姞锛圓utoExplode 姣忛厤缃彧寤轰竴涓級
    If swAssy.GetExplodedViewCount() = 0 Then
        bOK = swAssy.AutoExplode()
        swModel.EditRebuild3
    Else
        bOK = True
    End If

    sView = LatestExplodeViewName(swAssy)
    If Len(sView) = 0 Then
        MsgBox "娌℃湁鐢熸垚鐖嗙偢瑙嗗浘銆傛帓鏌ワ細" & vbCrLf & _
               "1) 瑁呴厤浣撹嚦灏戣鏈?2 涓浂閮ㄤ欢锛? & vbCrLf & _
               "2) 涓嶈兘澶勫湪鈥滃湪浣嶇紪杈戦浂浠?/ 缂栬緫瀛愯閰嶄綋鈥濈姸鎬侊紱" & vbCrLf & _
               "3) 璇ラ厤缃彲鑳藉凡琚攣瀹氭垨宸插瓨鍦ㄧ垎鐐歌鍥句絾鏈縺娲汇€?, _
               vbExclamation, "涓€閿嚜鍔ㄧ垎鐐?
        Exit Sub
    End If

    ' 婵€娲?+ 鏄剧ず
    On Error Resume Next
    swAssy.ShowExploded2 True, sView
    If Err.Number <> 0 Then
        Err.Clear
        swAssy.ShowExploded True
    End If
    On Error GoTo 0

    If UNIFORM_SPACING_MM > 0# Then ApplyUniformSpacing swModel, UNIFORM_SPACING_MM

    swModel.EditRebuild3
    swModel.ViewZoomtofit2

    Debug.Print "鐖嗙偢瑙嗗浘=" & sView & "  姝ラ鏁?" & StepCount(swModel)
    MsgBox "鐖嗙偢瑙嗗浘锛? & sView & vbCrLf & _
           "鐖嗙偢姝ラ鏁帮細" & StepCount(swModel) & vbCrLf & vbCrLf & _
           "鏁堟灉涓嶆弧鎰?鈫?杩愯 2_ExplodeTune.bas 璋冮棿璺濓紝鎴栨墜鍔ㄦ嫋涓€涓浂浠跺悗" & vbCrLf & _
           "鍕鹃€?PropertyManager 閲岀殑鈥滄嫋鍔ㄦ椂鑷姩璋冩暣闆堕儴浠堕棿璺濃€濄€?, _
           vbInformation, "涓€閿嚜鍔ㄧ垎鐐?
End Sub


'--------------------------------------------------------------------
' 鍙栨渶鍚庝竴涓紙鏈€鏂扮殑锛夌垎鐐歌鍥惧悕
'--------------------------------------------------------------------
Private Function LatestExplodeViewName(swAssy As SldWorks.AssemblyDoc) As String
    Dim v As Variant

    On Error Resume Next
    If swAssy.GetExplodedViewCount() <= 0 Then Exit Function
    v = swAssy.GetExplodedViewNames()
    If IsArray(v) Then
        If UBound(v) >= LBound(v) Then LatestExplodeViewName = CStr(v(UBound(v)))
    End If
    On Error GoTo 0
End Function


'--------------------------------------------------------------------
' 褰撳墠閰嶇疆鐨勭垎鐐告楠ゆ暟
'--------------------------------------------------------------------
Private Function StepCount(swModel As SldWorks.ModelDoc2) As Long
    On Error Resume Next
    StepCount = swModel.ConfigurationManager.ActiveConfiguration.GetNumberOfExplodeSteps()
    If Err.Number <> 0 Then StepCount = -1
    On Error GoTo 0
End Function


'--------------------------------------------------------------------
' 鎶婂綋鍓嶉厤缃唴鎵€鏈夌垎鐐告楠ょ殑璺濈缁熶竴涓?dMM 姣背
'--------------------------------------------------------------------
Private Sub ApplyUniformSpacing(swModel As SldWorks.ModelDoc2, ByVal dMM As Double)
    Dim swCfg  As SldWorks.Configuration
    Dim swStep As SldWorks.ExplodeStep
    Dim i As Long, n As Long

    On Error Resume Next
    Set swCfg = swModel.ConfigurationManager.ActiveConfiguration
    If swCfg Is Nothing Then Exit Sub

    n = swCfg.GetNumberOfExplodeSteps()
    For i = 0 To n - 1
        Set swStep = swCfg.GetExplodeStep(i)
        If Not swStep Is Nothing Then swStep.ExplodeDistance = dMM / 1000#
        Set swStep = Nothing
    Next i
    On Error GoTo 0
End Sub
