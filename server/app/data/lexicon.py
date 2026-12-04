"""关键词源表：领域词与实体词。

格式：类别 -> (基础权重, "词条,词条==别名1,别名2")
由 tools/build_keywords.py 展开成 data/keywords.json。
"""

LEXICON: dict[str, tuple[float, str]] = {
    "ai": (0.85, "大模型,大语言模型==LLM,large language model,语言模型,多模态==multimodal,多模态模型,推理模型,思维链==chain of thought,CoT,智能体==AI agent,agent,提示词==prompt,提示工程,prompt engineering,微调==fine-tuning,fine tuning,蒸馏==distillation,模型蒸馏,量化==quantization,模型量化,预训练==pre-training,pretraining,对齐==alignment,RLHF,人类反馈强化学习,幻觉==hallucination,模型幻觉,上下文窗口==context window,上下文长度,Token==token,词元,开源模型==open source model,开源大模型,闭源模型,模型权重,文生图==text to image,T2I,文生视频==text to video,T2V,图生视频,视频生成,语音合成==TTS,text to speech,语音识别==ASR,speech recognition,机器翻译==machine translation,MT,计算机视觉==computer vision,CV,自然语言处理==NLP,natural language processing,强化学习==reinforcement learning,RL,深度学习==deep learning,DL,神经网络==neural network,Transformer,注意力机制==attention,扩散模型==diffusion model,生成式AI==generative AI,AIGC,生成式人工智能,具身智能==embodied AI,具身大模型,世界模型==world model,模型即服务==MaaS,推理成本,算力,训练数据,数据标注,合成数据==synthetic data,模型评测,基准测试==benchmark,越狱==jailbreak,提示词注入,模型安全,内容审核,OpenAI,Anthropic,DeepSeek,Mistral,Meta AI,GPT,Claude,Gemini,Llama,Qwen,通义千问,文心一言,豆包,Kimi,智谱,MiniMax,阶跃星辰"),
    "chip": (0.8, "芯片==chip,集成电路,IC,半导体==semiconductor,晶圆==wafer,晶圆代工,光刻机==lithography machine,光刻,光刻胶,刻蚀机,薄膜沉积,先进制程,3纳米,2纳米,5纳米,封装==packaging,先进封装,CoWoS,HBM,高带宽内存,DRAM,内存颗粒,NAND,闪存,GPU,CPU,NPU,TPU,ASIC,FPGA,SoC,算力芯片,AI芯片,推理芯片,训练卡,英伟达==NVIDIA,AMD,英特尔==Intel,高通==Qualcomm,联发科==MediaTek,ARM,台积电==TSMC,三星电子,中芯国际,华虹,ASML,应用材料,泛林,寒武纪,海光,壁仞,摩尔线程,燧原,存储芯片,芯片短缺,制裁,出口管制"),
    "tech": (0.6, "云计算==cloud computing,云服务,数据中心==data center,IDC,服务器,液冷,风冷,边缘计算==edge computing,物联网==IoT,internet of things,5G,5G-A,6G,基站,毫米波,Wi-Fi 7,Wi-Fi 6,蓝牙,星闪,操作系统==operating system,OS,鸿蒙==HarmonyOS,鸿蒙系统,安卓==Android,安卓系统,iOS,iPadOS,macOS,Windows,Linux,开源==open source,开源社区,GitHub,开发者==developer,程序员,码农,编程语言,Python,Java,Rust,Go语言,TypeScript,数据库==database,向量数据库,区块链==blockchain,Web3,元宇宙==metaverse,数字孪生==digital twin,量子计算==quantum computing,量子芯片,隐私计算,联邦学习,网络安全==cybersecurity,信息安全,零信任,漏洞,勒索软件,云计算厂商,阿里云,腾讯云,华为云,AWS,Azure"),
    "mobile": (0.6, "智能手机==smartphone,手机,折叠屏==foldable,折叠手机,直板机,旗舰机,中端机,千元机,芯片平台,骁龙==Snapdragon,天玑==Dimensity,麒麟,影像,潜望长焦,主摄,传感器,快充,无线充电,电池容量,硅碳负极,屏幕,OLED,mini LED,LTPO,高频调光,卫星通信,双向北斗,手机系统,系统更新,推送,华为==Huawei,荣耀==HONOR,小米==Xiaomi,OPPO,vivo,一加==OnePlus,真我==realme,iQOO,苹果==Apple,iPhone,iPad,Apple Watch,AirPods,Vision Pro,三星==Samsung,Galaxy,谷歌==Google,Pixel,魅族,努比亚,红魔,中兴,传音,发布会,开箱,评测,跑分"),
    "ev": (0.65, "新能源汽车==EV,electric vehicle,电动车,纯电==BEV,插混==PHEV,增程==EREV,混动==HEV,固态电池==solid state battery,半固态电池,磷酸铁锂==LFP,三元锂,钠离子电池,电池包,电芯,热失控,续航,补能,充电桩==charging pile,超充,换电,800V,高压平台,电驱,碳化硅,智能驾驶==smart driving,自动驾驶,辅助驾驶,城市NOA,高速NOA,端到端,激光雷达==LiDAR,比亚迪==BYD,特斯拉==Tesla,蔚来==NIO,小鹏==XPeng,理想==Li Auto,零跑,哪吒,极氪,问界,智界,享界,尊界,小米汽车,小米SU7,小米YU7,Model 3,Model Y,Cybertruck,大众,丰田,本田,宝马,奔驰,奥迪,沃尔沃,价格战,以旧换新,购置税,补贴"),
    "auto": (0.45, "汽车==car,整车,燃油车,发动机,变速箱,底盘,轮胎,刹车,悬架,四驱,车机,智能座舱,座舱芯片,车规级,召回,碰撞测试,二手车,保值率,车险,驾照,驾考,科目二,摩托车,踏板车,机车,商用车,重卡,轻卡"),
    "business": (0.55, "营收==revenue,净利润,毛利率,财报==earnings,上市==IPO,招股书,估值,融资,独角兽,并购==M&A,收购,重组,裁员==layoff,招聘,扩招,供应链==supply chain,代工,产能,出海==going global,跨境电商,本地化,市场份额,出货量,增长率,价格战,补贴,促销,品牌,渠道,经销商,加盟,创业==startup,创始人,合伙人,商业模式,订阅制,会员,反垄断,合规,监管"),
    "finance": (0.5, "股市==stock market,A股,港股,美股,指数,上证指数,纳斯达克,标普500,基金==fund,ETF,公募,私募,债券,国债,收益率,利率==interest rate,降息,加息,央行,通胀==inflation,CPI,PPI,汇率==exchange rate,人民币,美元,黄金==gold,原油,大宗商品,房地产==real estate,楼市,房贷,消费贷,信用卡,理财,支付,数字人民币,跨境支付"),
    "policy": (0.55, "政策==policy,新规,通知,征求意见稿,两会,政府工作报告,十四五,十五五,补贴,退税,减税降费,监管==regulation,备案,牌照,准入,数据安全,个人信息保护,隐私,劳动法,社保,公积金,个税,生育,育儿补贴,托育,养老,延迟退休,养老金,教育改革,双减,高考,乡村振兴,县域经济,城市更新,城中村改造"),
    "health": (0.55, "健康==health,医疗,医院,门诊,甲亢==hyperthyroidism,甲状腺,甲减,胃溃疡,幽门螺杆菌,胃镜,糖尿病,血糖,胰岛素,高血压,血脂,心血管,减重,减脂,肥胖,司美格鲁肽,GLP-1,睡眠,失眠,焦虑,抑郁,体检,肿瘤,癌症,免疫治疗,疫苗,流感,支原体,呼吸道,中医,针灸,推拿,医美,皮肤,痤疮,脱发,营养,蛋白质,膳食纤维,维生素"),
    "science": (0.45, "科研==research,论文,期刊,同行评议,实验,样本,对照组,显著性,物理,量子,粒子,核聚变,化学,材料,催化剂,电池材料,生物,基因,细胞,蛋白,天文,望远镜,系外行星,黑洞,气候,碳排放,碳中和,温室气体,考古,化石,遗址,数学,算法,复杂度,诺贝尔奖,院士"),
    "space": (0.4, "航天==space,火箭,卫星,发射,载人航天,空间站,航天员,月球,火星,探测器,着陆,商业航天,可回收火箭,星链==Starlink,北斗,遥感,低轨星座"),
    "energy": (0.45, "光伏==solar,组件,硅片,逆变器,风电,海上风电,风机,储能==energy storage,储能电站,核电,小堆,核能,氢能,电解槽,绿氢,电网,特高压,电力现货,煤炭,天然气,油价,成品油"),
    "security": (0.45, "漏洞==vulnerability,补丁,0day,黑客==hacker,攻击,APT,勒索,钓鱼,木马,病毒,数据泄露,撞库,黑产,等级保护,等保,渗透测试,隐私,人脸识别,定位"),
    "gaming": (0.4, "游戏==game,手游,端游,主机,3A,独立游戏,买断制,内购,电竞==esports,战队,联赛,赛事,Steam,PlayStation,Xbox,Switch,米哈游,腾讯游戏,网易游戏,原神,王者荣耀,黑神话悟空,英雄联盟,LPL,显卡,帧率,光追"),
    "entertainment": (0.35, "电影==film,票房,导演,演员,剧集,综艺,纪录片,动画,流媒体==streaming,长视频,短视频,音乐,演唱会,专辑,版权,明星,代言,塌房,绯闻,短视频平台,抖音,快手,B站,小红书"),
    "sports": (0.35, "体育,足球,篮球,乒乓球,羽毛球,世界杯,奥运会,亚运会,全运会,中超,CBA,NBA,英超,欧冠,马拉松,健身,跑步,骑行,运动员,教练,转会,夺冠"),
    "consumer": (0.35, "消费==consumption,零售,电商,直播带货,双十一,618,促销,优惠券,性价比,平替,国货,白牌,会员店,山姆,Costco,胖东来,咖啡,茶饮,奶茶,瑞幸,霸王茶姬,蜜雪冰城,白酒,啤酒,气泡酒,威士忌,家电,空调,冰箱,洗衣机,扫地机器人,数码,耳机,音箱,相机,无人机"),
    "travel": (0.3, "旅游==travel,出行,自驾,跟团,机票,酒店,民宿,签证,景区,门票,预约,免票,高铁,动车,火车站,机场,攻略,打卡,Citywalk,露营"),
    "food": (0.3, "美食,餐厅,外卖,预制菜,食品安全,添加剂,保质期,营养,热量,低脂,代糖,菜谱,烘焙,空气炸锅"),
    "education": (0.3, "教育,学校,教师,学生,高考,中考,考研,考公,职业培训,技能证书,认证,在线教育,课程,教材,留学,申请,托福,雅思"),
    "career": (0.35, "职场,就业,求职,面试,简历,薪酬,年终奖,加班,35岁,灵活就业,自由职业,副业,晋升,跳槽,裁员,离职,远程办公,混合办公"),
    "social": (0.3, "社会,民生,公共服务,基层,社区,网格,物业,业主,人口,出生率,老龄化,结婚率,交通,地铁,公交,拥堵,天气,暴雨,台风,高温,地震"),
    "international": (0.4, "国际,外交,会谈,峰会,美国==US,美国大选,白宫,美联储,欧盟,英国,德国,法国,日本,韩国,印度,俄罗斯,乌克兰,中东,以色列,伊朗,沙特,关税==tariff,贸易战,制裁,G20,APEC,联合国,WTO"),
    "media": (0.3, "媒体,记者,报道,专访,舆论,热搜,谣言,辟谣,自媒体,公众号,视频号,版权,转载,原创"),
}

ENTITIES: dict[str, tuple[float, str]] = {
    "company": (0.75, "苹果==Apple,微软==Microsoft,谷歌==Google,亚马逊==Amazon,Meta,奈飞==Netflix,英伟达==NVIDIA,英特尔==Intel,AMD,高通==Qualcomm,博通==Broadcom,美光,德州仪器,台积电==TSMC,三星电子,SK海力士,索尼==Sony,任天堂,松下,佳能,尼康,特斯拉==Tesla,丰田,本田,日产,大众,宝马,奔驰,奥迪,保时捷,福特,通用汽车,阿里==阿里巴巴,腾讯,字节跳动,百度,美团,京东,拼多多,网易,快手,滴滴,小米,华为,荣耀,OPPO,vivo,联想,中兴,大疆,比亚迪,蔚来,小鹏,理想汽车,零跑,吉利,长城汽车,上汽,广汽,奇瑞,长安汽车,赛力斯,宁德时代,比亚迪电子,立讯精密,富士康,工业富联,中芯国际,长江存储,长鑫存储,韦尔股份,北方华创,OpenAI,Anthropic,xAI,Mistral,Stability AI,Hugging Face,Scale AI,Perplexity,深度求索==DeepSeek,月之暗面==Moonshot,智谱AI,百川智能,零一万物,阶跃星辰,面壁智能,MiniMax,商汤,旷视,云从,依图,科大讯飞,浪潮信息,中科曙光,紫光股份,新华三"),
    "product": (0.7, "iPhone,iPad,MacBook,Apple Watch,AirPods,Vision Pro,Mac mini,Mac Studio,Galaxy S,Galaxy Z Fold,Galaxy Z Flip,Pixel,OnePlus,Nothing Phone,Mate 系列,Pura 系列,nova 系列,小米数字系列,Redmi,K系列,Find X,Reno,Switch,PlayStation 5,Xbox Series X,Steam Deck,Model 3,Model Y,Model S,Model X,Cybertruck,小米SU7,小米YU7,仰望U8,腾势D9,极氪001,理想L9,理想MEGA,问界M9,问界M8,小鹏G6,小鹏MONA,蔚来ET5,乐道L60,智界S7,享界S9,尊界S800,零跑C16,深蓝S7,阿维塔12,岚图梦想家,汉EV,唐DM,海豹,海鸥,宋PLUS,元PLUS,秦PLUS,腾势N9,RTX,GeForce,Radeon,Ryzen,酷睿==Core,至强==Xeon,骁龙==Snapdragon,天玑==Dimensity,麒麟,Exynos,M系列芯片,A系列芯片,H系列芯片,昇腾,鲲鹏,寒武纪思元,GPT,Claude,Gemini,Llama,Qwen,DeepSeek-V,DeepSeek-R,Kimi,豆包,文心,混元,星火,GLM,Midjourney,Stable Diffusion,Sora,Runway,可灵,即梦,海螺,Docker,Kubernetes,React,Flutter,PyTorch,TensorFlow,vLLM,Ollama"),
    "city": (0.4, "北京,上海,广州,深圳,杭州,成都,重庆,武汉,西安,南京,苏州,天津,长沙,郑州,合肥,青岛,宁波,东莞,佛山,无锡,济南,福州,厦门,泉州,南昌,昆明,贵阳,南宁,海口,三亚,沈阳,大连,长春,哈尔滨,石家庄,太原,兰州,银川,西宁,乌鲁木齐,呼和浩特,拉萨,香港,澳门,台北,新竹,高雄,新加坡,东京,大阪,首尔,釜山,纽约,旧金山,硅谷,西雅图,波士顿,洛杉矶,伦敦,巴黎,柏林,慕尼黑,阿姆斯特丹,迪拜,孟买,班加罗尔"),
    "institution": (0.55, "工信部,发改委,财政部,商务部,央行==中国人民银行,证监会,市场监管总局,网信办,国家能源局,国家卫健委,医保局,教育部,科技部,海关总署,统计局,中科院,中国工程院,社科院,清华,北大,浙大,上海交大,复旦,中科大,哈工大,北航,华中科大,西安交大,南京大学,武汉大学,中山大学,电子科大,MIT,斯坦福,伯克利,卡内基梅隆,牛津,剑桥,ETH,IEEE,ACM,Nature,Science,Cell,柳叶刀,NEJM,arXiv,信通院,赛迪,IDC,Gartner,Canalys,Counterpoint,彭博,路透,日经"),
    "policy_doc": (0.5, "政府工作报告,中央经济工作会议,十四五规划,十五五规划,新质生产力,全国统一大市场,数据二十条,个人信息保护法,数据安全法,网络安全法,反垄断法,消费者权益保护法,生成式人工智能服务管理暂行办法,算法推荐管理规定,深度合成管理规定,以旧换新,消费券,专项债,超长期特别国债,双碳目标,能耗双控,绿电交易,碳市场,带薪年休假,社保入税,公积金新政,房贷利率"),
    "sports_team": (0.35, "国足,国乒,国羽,中国女排,中国男篮,皇马,巴萨,曼联,曼城,利物浦,阿森纳,拜仁,巴黎圣日耳曼,湖人,勇士,凯尔特人,独行侠,掘金,太阳,辽宁男篮,广东男篮,浙江男篮,北京首钢,上海海港,上海申花,山东泰山,北京国安,成都蓉城,T1,Gen.G,JDG,BLG,WBG,TES,EDG,RNG"),
    "work": (0.3, "原神,崩坏星穹铁道,绝区零,王者荣耀,和平精英,蛋仔派对,第五人格,永劫无间,黑神话悟空,艾尔登法环,赛博朋克2077,塞尔达传说,超级马力欧,宝可梦,我的世界,使命召唤,堡垒之夜,三体,流浪地球,封神,哪吒,热辣滚烫,漫长的季节,繁花,狂飙,庆余年,甄嬛传,最后生还者,权力的游戏,怪奇物语,鱿鱼游戏,奥本海默,沙丘,蜘蛛侠,复仇者联盟"),
    "drug": (0.5, "司美格鲁肽==semaglutide,替尔泊肽,利拉鲁肽,二甲双胍,胰岛素,阿莫西林,头孢,奥美拉唑,雷贝拉唑,铝碳酸镁,布洛芬,对乙酰氨基酚,阿司匹林,他汀,氯吡格雷,甲巯咪唑,丙硫氧嘧啶,左甲状腺素,PD-1,PD-L1,ADC,单抗,双抗,CAR-T,mRNA疫苗"),
    "tech_term": (0.55, "端到端==end to end,端侧,云端,混合推理,RAG,检索增强,向量化,embedding,语义检索,MoE,混合专家,稀疏激活,参数规模,上下文,长文本,长上下文,记忆机制,Agentic,工作流,编排,工具调用,function calling,微服务,容器化,CI/CD,DevOps,灰度发布,AB测试,低代码,无代码,自动化,爬虫,接口,API,SDK,数字人,虚拟主播,动作捕捉,渲染,实时渲染"),
}
