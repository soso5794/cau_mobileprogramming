package com.example.exercise_assist

import android.app.Activity
import android.os.Bundle
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Button

class RunningPermissionsActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 64, 32, 32)
        }
        layout.addView(TextView(this).apply {
            text = "러닝 기록 접근 안내\n\n운동·거리·GPS 경로 읽기 권한은 러닝 기록과 상세 경로를 표시하는 데 사용해요. " +
                "가져온 기록은 현재 기기의 앱 저장소에 계정별로 보관하며 서버로 보내지 않아요. " +
                "Health Connect의 원본 기록은 수정하지 않아요.\n\n설정에서 권한을 철회할 수 있어요. " +
                "권한을 철회해도 이미 가져온 기록은 앱 저장소에 남으며, Android 앱 데이터 삭제로 지울 수 있어요. " +
                "지도 배경은 외부 지도 서비스를 사용해요."
            textSize = 18f
        })
        layout.addView(Button(this).apply { text = "닫기"; setOnClickListener { finish() } })
        setContentView(android.widget.ScrollView(this).apply { addView(layout) })
    }
}
