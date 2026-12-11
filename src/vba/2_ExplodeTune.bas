'=====================================================================
' 2_ExplodeTune.bas  鈥斺€?鎵归噺璋冩暣宸叉湁鐖嗙偢瑙嗗浘鐨勯棿璺濓紙涓ょ妯″紡锛?'---------------------------------------------------------------------
' 鍦烘櫙锛欰utoExplode锛堟垨 3_ExplodeSelected.bas锛夊嚭鐨勭垎鐐稿浘鈥滃お鎸?澶暎鈥濓紝
'       涓€涓閰嶅姩杈勫嚑鍗佷釜鐖嗙偢姝ラ锛屾墜鏀硅鍛?鈥斺€?鐢ㄦ湰瀹忎竴娆℃敼瀹屻€?'
' 鐢ㄦ硶锛?'   1) 瑁呴厤浣撳浜?鐖嗙偢鐘舵€侊紙ConfigurationManager 閲屽凡灞曞紑 ExplView*锛夛紱
'   2) 杩愯 main      鈫?寮规杈撳叆缁熶竴闂磋窛(mm)锛屼緥濡?25
'      杩愯 scaleAll  鈫?寮规杈撳叆缂╂斁绯绘暟锛屼緥濡?1.5锛堟斁澶?50%锛夈€?.6锛堟敹绱э級
'   3) 瀹屾垚鍚庤嚜鍔ㄩ噸寤?+ 缂╂斁鍒版暣灞忋€?'
' API锛欼Configuration::GetNumberOfExplodeSteps / GetExplodeStep
'      IExplodeStep::ExplodeDistance锛堣鍐欙紝鍗曚綅锛氱背锛?'=====================================================================
Option Explicit


'---------- 妯″紡 A锛氬叏閮ㄦ楠ょ粺涓€鎴愬悓涓€涓棿璺?mm) ----------
Sub main()
    Dim swModel As SldWorks.ModelDoc2
    Dim sIn     As String
    Dim dMM     As Double

    Set swModel = CheckAssembly()
    If swModel Is Nothing Then Exit Sub

    sIn = InputBox("杈撳叆鎵€鏈夌垎鐐告楠ょ殑缁熶竴闂磋窛锛堝崟浣?mm锛夛細", "缁熶竴鐖嗙偢闂磋窛", "25")
    If Len(Trim$(sIn)) = 0 Then Exit Sub
    If Not IsNumeric(sIn) Then MsgBox "璇疯緭鍏ユ暟瀛椼€?, vbExclamation: Exit Sub

    dMM = CDbl(sIn)
    If dMM <= 0 Then MsgBox "闂磋窛蹇呴』澶т簬 0銆?, vbExclamation: Exit Sub

    Report swModel, "缁熶竴闂磋窛 " & Format$(dMM, "0.##") & " mm", SetSpacing(swModel, dMM, False, 1#)
End Sub


'---------- 妯″紡 B锛氭寜绯绘暟绛夋瘮缂╂斁锛堜繚鐣欏師姣斾緥鍏崇郴锛?----------
Sub scaleAll()
    Dim swModel As SldWorks.ModelDoc2
    Dim sIn     As String
    Dim dK      As Double

    Set swModel = CheckAssembly()
    If swModel Is Nothing Then Exit Sub

    sIn = InputBox("杈撳叆缂╂斁绯绘暟锛?.5 = 鏀惧ぇ 50%锛?.6 = 鏀剁揣鍒?60%锛夛細", "绛夋瘮缂╂斁鐖嗙偢闂磋窛", "1.5")
    If Len(Trim$(sIn)) = 0 Then Exit Sub
    If Not IsNumeric(sIn) Then MsgBox "璇疯緭鍏ユ暟瀛椼€?, vbExclamation: Exit Sub

    dK = CDbl(sIn)
    If dK <= 0 Then MsgBox "绯绘暟蹇呴』澶т簬 0銆?, vbExclamation: Exit Sub

    Report swModel, "闂磋窛 脳" & Format$(dK, "0.##"), SetSpacing(swModel, 0#, True, dK)
End Sub


'--------------------------------------------------------------------
' 鏍稿績锛氶€愭楠ゆ敼 ExplodeDistance
'   bScale=True  鈫?new = old * dK
'   bScale=False 鈫?new = dMM / 1000锛堢背锛?'--------------------------------------------------------------------
Private Function SetSpacing(swModel As SldWorks.ModelDoc2, _
                            ByVal dMM As Double, _
                            ByVal bScale As Boolean, _
                            ByVal dK As Double) As Long
    Dim swCfg   As SldWorks.Configuration
    Dim swStep  As SldWorks.ExplodeStep
    Dim i As Long, n As Long, done As Long
    Dim dNew As Double

    On Error Resume Next
    Set swCfg = swModel.ConfigurationManager.ActiveConfiguration
    If swCfg Is Nothing Then Exit Function
    n = swCfg.GetNumberOfExplodeSteps()
    If Err.Number <> 0 Or n <= 0 Then
        Err.Clear
        Exit Function
    End If

    For i = 0 To n - 1
        Set swStep = swCfg.GetExplodeStep(i)
        If Not swStep Is Nothing Then
            If bScale Then
                dNew = swStep.ExplodeDistance * dK
            Else
                dNew = dMM / 1000#
            End If
            If dNew > 0 Then
                swStep.ExplodeDistance = dNew
                If Err.Number = 0 Then done = done + 1
                Err.Clear
            End If
        End If
        Set swStep = Nothing
    Next i

    swModel.EditRebuild3
    swModel.ViewZoomtofit2
    SetSpacing = done
    On Error GoTo 0
End Function


'--------------------------------------------------------------------
Private Function CheckAssembly() As SldWorks.ModelDoc2
    Dim swModel As SldWorks.ModelDoc2
    Set swModel = Application.SldWorks.ActiveDoc

    If swModel Is Nothing Then
        MsgBox "璇峰厛鎵撳紑瑁呴厤浣撱€?, vbExclamation
        Exit Function
    End If
    If swModel.GetType <> swDocASSEMBLY Then
        MsgBox "褰撳墠鏂囨。涓嶆槸瑁呴厤浣撱€?, vbExclamation
        Set swModel = Nothing
        Exit Function
    End If
    Set CheckAssembly = swModel
End Function


'--------------------------------------------------------------------
Private Sub Report(swModel As SldWorks.ModelDoc2, ByVal sMode As String, ByVal n As Long)
    If n <= 0 Then
        MsgBox "娌℃湁鍙皟鏁寸殑鐖嗙偢姝ラ銆? & vbCrLf & _
               "璇峰厛瀵硅閰嶄綋鎵ц 瑁呴厤浣?> 鐖嗙偢瑙嗗浘锛堟垨杩愯 1_ExplodeAuto.bas锛夈€?, _
               vbExclamation, "璋冩暣鐖嗙偢闂磋窛"
        Exit Sub
    End If
    Debug.Print sMode & " 鈫?" & n & " 涓楠?
    MsgBox sMode & vbCrLf & "宸蹭慨鏀?" & n & " 涓垎鐐告楠ゃ€?, vbInformation, "璋冩暣鐖嗙偢闂磋窛"
End Function
