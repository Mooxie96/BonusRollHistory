-- BonusRollHistory/languages/zhCN.lua
-- Brainrot bilingual (EN/zh) alternating lines, exactly one %s per line

local L = {}

L.FUNNY_TEMPLATES = {
    "Sha of Anger Emotional Overload 怒之煞 情绪过载 Step Into Sadness 踩进悲伤区域 Receive Reward 获得%s",
    "Emperor Mogu Business Consultant 魔古皇帝 商业顾问 Press Button 按下按钮 Discuss Synergy 协作得到%s",
    "Lei Shi Shy Woman 羚湿 害羞女士 Disappears Again 再次消失 Pretend Not See 假装没看见 Pocket Reward 收到%s",
    "Garalon Big Leg Test 大腿 友情测试 Avoid Touch Bug 不要摸虫 Friendship Certified 颁发%s",
    "Tsulong Day Shift Healer 日班 治疗师 Night Shift Supervisor 夜班主管 Share Reward 分配%s",
    "Amber Shaper Experiment 琥珀造物 实验 Failure Confirmed 实验失败 Orange Soup 橙汤发放%s",
    "Vizier In Air 空中王 Stop Breathing 停止呼吸 Forget Oxygen 忘记空气 掉落%s",
    "Wind Lord Mantid Manager 风领主 虫族管理层 Call Meeting 召开会议 Get Fired 被解雇 赔偿%s",
    "Zorlok Karaoke Session 左洛克 卡拉OK环节 Sing Too Loud 唱太大声 Explode Happiness 幸福爆炸%s",
    "Garrosh Install Update 加尔鲁什 安装更新 Requires Restart 需要重启 Find Reward 找到%s",
    "Stone Guards Three Dog Puzzle 石守卫 三狗拼图 Brain Deleted 脑力删除 Grant Prize 发放%s",
    "Feng the Accursed Arcane Appliance 冯却邪 奥术家电 Unplug Gently 轻轻拔插 Give Compensation 补偿%s",
    "Gara’jal Spirit Hotline 加拉隆 灵魂热线 Cross Over 穿越边界 Bring Back Souvenir 带回纪念品%s",
    "Spirit Kings Conference 四王 精神会议 Start PowerPoint 打开幻灯片 Approve Budget 批准%s",
    "Elegon Electric Dragon 优雅龙 电力龙 Fly To Space 飞向太空 Deliver Star Prize 交付%s",
    "Will of Emperor Dance Battle 皇帝意志 舞蹈对决 Too Many Steps 步骤太多 Consolation Prize 安慰奖%s",
    "Protectors Endless Office 守护者 无尽办公室 HR Procedure 人事流程 Stamp Complete 盖章领取%s",
    "Tsulong Therapy Session 曙光 龙情绪治疗 Breathe Deep 深呼吸 Exit With Gift 带走%s",
    "Sha of Fear Workplace Training 恐惧之煞 工作培训 Self Reflection 自我反思 Receive Certificate 领取%s",
    "Jin’rokh Electric Soup 金罗克 电汤泳池 Throw Again 再次投掷 Invoice Arrives 收到账单%s",
    "Horridon Door Festival 赫利东 开门节 Push Every Gate 推遍各门 Collect Reward 收取%s",
    "Council of Elders Group Project 长老议会 小组作业 Share Blame 共同背锅 Distribute Loot 分发%s",
    "Tortos Pizza Turtle 托多斯 披萨海龟 Kick Shell 踢龟平台 Pick Topping 选择配料%s",
    "Megaera Hydra Therapy 梅賈拉 九头蛇治疗 Talk About Trauma 讨论创伤 Leave With Gift 带走%s",
    "Ji-Kun Sky Buffet 鸡坤 天空自助 Glide Carefully 小心滑翔 Feather Tax 羽毛税退回%s",
    "Durumu Color Exam 杜鲁姆 色彩考试 Fail Instantly 立刻不合格 Acceptance Prize 领取%s",
    "Primordius Biology Lesson 原始体 生物课程 Revert Upgrades 升级回退 Lab Stipend 实验补助%s",
    "Dark Animus Emotion Engine 黑暗魔像 情绪引擎 Vent Anger 发泄愤怒 Floor Provides 地板提供%s",
    "Iron Qon Dog Parade 铁穹 将军遛狗 Spin In Fire 火中旋转 Participation Award 参与奖%s",
    "Twin Consorts Bedtime Story 双妃 睡前故事 Dream Overtime 梦境加班 Pillow Gift 枕头礼物%s",
    "Lei Shen Thunder God Router 雷神 无线路由器 Disconnect All Group 断开全团 Backstage Settlement 结算%s",
    "Ra-den Secret Manager 拉登 秘密经理 Accept Sacrifice 接受祭品 Return Package 回寄%s",
    "Immerseus Emotional Puddle 伊莫尔苏斯 情感水坑 Split By Trauma 因创伤分裂 Spit Out Reward 吐出%s",
    "Galakras Ground Forever 迦拉卡斯 地面永恒 Call Siege Tower 召唤攻城塔 Receive Treasury 收到%s",
    "Iron Juggernaut Oil Tears 钢铁巨兽 机油眼泪 Workplace Drill 生产演练 Lubricate With 润滑用%s"
}

L.UNKNOWN_INSTANCE = "未知副本"

BRH_Locale:RegisterLocale("zhCN", L)
