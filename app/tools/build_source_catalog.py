"""构建并验证 Sift 的内容源目录。

用法：
    python tools/build_source_catalog.py

会并发请求所有候选 RSS/Atom 地址，只把能返回条目的源写进
assets/sources/source_catalog.json。运行前确保本机能正常访问外网。
"""

from __future__ import annotations

import json
import re
import ssl
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "assets" / "sources" / "source_catalog.json"

# name, url, category, lang
CANDIDATES = [
    # 中文科技 / 互联网
    ("IT之家", "https://www.ithome.com/rss/", "科技", "zh"),
    ("少数派", "https://sspai.com/feed", "科技", "zh"),
    ("Solidot", "https://www.solidot.org/index.rss", "科技", "zh"),
    ("爱范儿", "https://www.ifanr.com/feed", "科技", "zh"),
    ("极客公园", "https://www.geekpark.net/rss", "科技", "zh"),
    ("量子位", "https://www.qbitai.com/feed", "AI", "zh"),
    ("InfoQ 中文", "https://www.infoq.cn/feed", "开发", "zh"),
    ("开源中国", "https://www.oschina.net/news/rss", "开发", "zh"),
    ("博客园", "https://feed.cnblogs.com/blog/sitehome/rss", "开发", "zh"),
    ("阮一峰的网络日志", "https://www.ruanyifeng.com/blog/atom.xml", "开发", "zh"),
    ("美团技术团队", "https://tech.meituan.com/feed/", "开发", "zh"),
    ("新浪科技", "https://rss.sina.com.cn/tech/rollnews.xml", "科技", "zh"),
    ("钛媒体", "https://www.tmtpost.com/rss.xml", "商业", "zh"),
    ("雷峰网", "https://www.leiphone.com/feed", "科技", "zh"),
    ("人民网科技", "http://www.people.com.cn/rss/it.xml", "科技", "zh"),
    ("36氪", "https://36kr.com/feed", "商业", "zh"),
    ("虎嗅", "https://www.huxiu.com/rss/0.xml", "商业", "zh"),
    ("品玩", "https://www.pingwest.com/feed", "科技", "zh"),
    ("机器之心", "https://www.jiqizhixin.com/rss", "AI", "zh"),
    ("cnBeta", "https://www.cnbeta.com.tw/backend.php", "科技", "zh"),
    ("快科技", "https://rss.mydrivers.com/rss.aspx?Tid=1", "科技", "zh"),
    ("爱活网", "https://www.evolife.cn/feed", "科技", "zh"),
    ("数字尾巴", "https://www.dgtle.com/rss", "科技", "zh"),
    ("威锋网", "https://www.feng.com/rss", "科技", "zh"),
    ("机核", "https://www.gcores.com/rss", "游戏", "zh"),
    ("触乐", "https://www.chuapp.com/feed", "游戏", "zh"),
    ("游研社", "https://www.yystv.cn/rss/feed", "游戏", "zh"),
    ("知乎日报", "https://www.zhihu.com/rss", "综合", "zh"),
    ("果壳", "https://www.guokr.com/rss/", "科学", "zh"),
    ("科学松鼠会", "http://songshuhui.net/feed", "科学", "zh"),
    ("环球科学", "https://www.huanqiukexue.com/feed", "科学", "zh"),
    # 中文生活 / 美食 / 健康
    ("下厨房", "https://www.xiachufang.com/rss/", "美食", "zh"),
    ("美食杰", "https://www.meishij.net/rss/", "美食", "zh"),
    ("心食谱", "https://www.xinshipu.com/rss/", "美食", "zh"),
    ("豆果美食", "https://www.douguo.com/rss", "美食", "zh"),
    ("美食天下", "https://www.meishichina.com/rss/", "美食", "zh"),
    ("什么值得买", "https://post.smzdm.com/feed/", "生活", "zh"),
    ("好好住", "https://www.haohaozhu.com/rss", "生活", "zh"),
    ("一兜糖", "https://www.yidoutang.com/rss", "生活", "zh"),
    ("丁香医生", "https://dxy.com/feed", "健康", "zh"),
    ("医学界", "https://www.yxj.org.cn/rss", "健康", "zh"),
    # 中文综合 / 财经 / 国际
    ("澎湃新闻", "https://www.thepaper.cn/rss_newsDetail_25950.xml", "综合", "zh"),
    ("界面新闻", "https://www.jiemian.com/rss/", "商业", "zh"),
    ("观察者网", "https://www.guancha.cn/rss/", "综合", "zh"),
    ("第一财经", "https://www.yicai.com/rss/", "财经", "zh"),
    ("华尔街见闻", "https://wallstreetcn.com/feed", "财经", "zh"),
    ("雪球", "https://xueqiu.com/hots/topic/rss", "财经", "zh"),
    ("中国新闻网", "https://www.chinanews.com.cn/rss/", "综合", "zh"),
    ("新华网", "http://www.xinhuanet.com/rss/", "综合", "zh"),
    ("人民网评论", "http://www.people.com.cn/rss/pinglun.xml", "综合", "zh"),
    ("南方周末", "http://www.infzm.com/rss/", "综合", "zh"),
    ("联合早报", "https://www.zaobao.com/rss/", "国际", "zh"),
    ("纽约时报中文网", "https://cn.nytimes.com/rss/", "国际", "zh"),
    ("BBC 中文", "https://feeds.bbci.co.uk/zhongwen/simp/rss.xml", "国际", "zh"),
    ("德国之声中文", "https://rss.dw.com/rdf/rss-chi-all", "国际", "zh"),
    ("法广中文", "https://www.rfi.fr/cn/rss", "国际", "zh"),
    ("美国之音中文", "https://www.voachinese.com/api/zrqiteuuiq", "国际", "zh"),
    ("端传媒", "https://theinitium.com/rss/", "国际", "zh"),
    # 汽车 / 体育
    ("汽车之家", "https://www.autohome.com.cn/rss/", "汽车", "zh"),
    ("42号车库", "https://www.42how.com/feed", "汽车", "zh"),
    ("盖世汽车", "https://auto.gasgoo.com/rss/", "汽车", "zh"),
    ("电动邦", "https://www.diandong.com/rss", "汽车", "zh"),
    ("虎扑", "https://bbs.hupu.com/rss", "体育", "zh"),
    ("懂球帝", "https://www.dongqiudi.com/rss", "体育", "zh"),
    # 国际科技 / 开发
    ("TechCrunch", "https://techcrunch.com/feed/", "科技", "en"),
    ("The Verge", "https://www.theverge.com/rss/index.xml", "科技", "en"),
    ("Wired", "https://www.wired.com/feed/rss", "科技", "en"),
    ("Ars Technica", "https://feeds.arstechnica.com/arstechnica/index", "科技", "en"),
    ("Engadget", "https://www.engadget.com/rss.xml", "科技", "en"),
    ("VentureBeat", "https://venturebeat.com/feed/", "商业", "en"),
    ("The Register", "https://www.theregister.com/headlines.atom", "科技", "en"),
    ("ZDNet", "https://www.zdnet.com/news/rss.xml", "科技", "en"),
    ("CNET", "https://www.cnet.com/rss/news/", "科技", "en"),
    ("TechRadar", "https://www.techradar.com/rss", "科技", "en"),
    ("Tom's Hardware", "https://www.tomshardware.com/feeds/all", "硬件", "en"),
    ("MacRumors", "https://feeds.macrumors.com/MacRumors-All", "科技", "en"),
    ("9to5Mac", "https://9to5mac.com/feed/", "科技", "en"),
    ("Android Authority", "https://www.androidauthority.com/feed/", "科技", "en"),
    ("XDA Developers", "https://www.xda-developers.com/feed/", "开发", "en"),
    ("GSMArena", "https://www.gsmarena.com/rss-news-reviews.php3", "科技", "en"),
    ("Phoronix", "https://www.phoronix.com/rss.php", "开发", "en"),
    ("LWN.net", "https://lwn.net/headlines/rss", "开发", "en"),
    ("GitHub Blog", "https://github.blog/feed/", "开发", "en"),
    ("Stack Overflow Blog", "https://stackoverflow.blog/feed/", "开发", "en"),
    ("DEV Community", "https://dev.to/feed", "开发", "en"),
    ("CSS-Tricks", "https://css-tricks.com/feed/", "开发", "en"),
    ("Smashing Magazine", "https://www.smashingmagazine.com/feed/", "设计", "en"),
    ("InfoQ", "https://feed.infoq.com/", "开发", "en"),
    ("The New Stack", "https://thenewstack.io/feed/", "开发", "en"),
    ("Kubernetes Blog", "https://kubernetes.io/feed.xml", "开发", "en"),
    # AI 实验室 / 研究
    ("OpenAI News", "https://openai.com/news/rss.xml", "AI", "en"),
    ("Google AI Blog", "https://blog.google/technology/ai/rss/", "AI", "en"),
    ("Google DeepMind", "https://deepmind.google/blog/rss.xml", "AI", "en"),
    ("Hugging Face Blog", "https://huggingface.co/blog/feed.xml", "AI", "en"),
    ("NVIDIA Blog", "https://blogs.nvidia.com/feed/", "AI", "en"),
    ("AWS Blog", "https://aws.amazon.com/blogs/aws/feed/", "开发", "en"),
    ("Microsoft Research", "https://www.microsoft.com/en-us/research/feed/", "学术", "en"),
    ("Meta AI Blog", "https://ai.meta.com/blog/rss/", "AI", "en"),
    ("BAIR Blog", "http://bair.berkeley.edu/blog/feed.xml", "学术", "en"),
    ("MIT News AI", "https://news.mit.edu/rss/topic/artificial-intelligence2", "AI", "en"),
    ("Stanford HAI", "https://hai.stanford.edu/news/rss.xml", "学术", "en"),
    ("arXiv cs.AI", "http://export.arxiv.org/rss/cs.AI", "学术", "en"),
    ("arXiv cs.LG", "http://export.arxiv.org/rss/cs.LG", "学术", "en"),
    ("arXiv cs.CL", "http://export.arxiv.org/rss/cs.CL", "学术", "en"),
    ("arXiv cs.CV", "http://export.arxiv.org/rss/cs.CV", "学术", "en"),
    # 科学 / 学术
    ("Nature", "https://www.nature.com/nature.rss", "科学", "en"),
    ("Science", "https://www.science.org/rss/news_current.xml", "科学", "en"),
    ("Scientific American", "https://www.scientificamerican.com/feed/", "科学", "en"),
    ("New Scientist", "https://www.newscientist.com/feed/home/", "科学", "en"),
    ("Quanta Magazine", "https://www.quantamagazine.org/feed/", "科学", "en"),
    ("Phys.org", "https://phys.org/rss-feed/", "科学", "en"),
    ("Space.com", "https://www.space.com/feeds/all", "科学", "en"),
    ("NASA Breaking News", "https://www.nasa.gov/rss/dyn/breaking_news.rss", "科学", "en"),
    ("Live Science", "https://www.livescience.com/feeds/all", "科学", "en"),
    ("Smithsonian Magazine", "https://www.smithsonianmag.com/rss/latest_articles/", "文化", "en"),
    ("ScienceDaily", "https://www.sciencedaily.com/rss/all.xml", "科学", "en"),
    ("EurekAlert", "https://www.eurekalert.org/rss.xml", "学术", "en"),
    ("Nature Communications", "https://www.nature.com/ncomms.rss", "学术", "en"),
    ("PNAS", "https://www.pnas.org/action/showFeed?type=etoc&feed=rss&jc=/pnas", "学术", "en"),
    ("Cell", "https://www.cell.com/cell/current.rss", "学术", "en"),
    ("ACM TechNews", "https://technews.acm.org/rss.cfm", "学术", "en"),
    # 商业 / 财经
    ("CNBC", "https://www.cnbc.com/id/100003114/device/rss/rss.html", "财经", "en"),
    ("MarketWatch", "http://feeds.marketwatch.com/marketwatch/topstories/", "财经", "en"),
    ("The Economist", "https://www.economist.com/finance-and-economics/rss.xml", "财经", "en"),
    ("Harvard Business Review", "https://feeds.hbr.org/harvardbusiness", "商业", "en"),
    ("McKinsey Insights", "https://www.mckinsey.com/insights/rss", "商业", "en"),
    ("Strategy+Business", "https://www.strategy-business.com/rss", "商业", "en"),
    ("Fast Company", "https://www.fastcompany.com/rss", "商业", "en"),
    ("Inc.", "https://www.inc.com/rss.xml", "商业", "en"),
    # 生活 / 美食 / 健康
    ("Lifehacker", "https://lifehacker.com/rss", "生活", "en"),
    ("Apartment Therapy", "https://www.apartmenttherapy.com/rss", "生活", "en"),
    ("Real Simple", "https://www.realsimple.com/rss", "生活", "en"),
    ("Good Housekeeping", "https://www.goodhousekeeping.com/rss", "生活", "en"),
    ("Zen Habits", "https://zenhabits.net/feed/", "生活", "en"),
    ("Serious Eats", "https://www.seriouseats.com/rss", "美食", "en"),
    ("Food52", "https://food52.com/blog/rss", "美食", "en"),
    ("Bon Appétit", "https://www.bonappetit.com/feed/rss", "美食", "en"),
    ("Epicurious", "https://www.epicurious.com/feed/rss", "美食", "en"),
    ("Allrecipes", "https://www.allrecipes.com/feed/", "美食", "en"),
    ("Simply Recipes", "https://www.simplyrecipes.com/feed", "美食", "en"),
    ("The Kitchn", "https://www.thekitchn.com/rss", "美食", "en"),
    ("Smitten Kitchen", "https://smittenkitchen.com/feed/", "美食", "en"),
    ("Budget Bytes", "https://www.budgetbytes.com/feed/", "美食", "en"),
    ("Minimalist Baker", "https://minimalistbaker.com/feed/", "美食", "en"),
    ("Love and Lemons", "https://www.loveandlemons.com/feed/", "美食", "en"),
    ("Cookie and Kate", "https://cookieandkate.com/feed/", "美食", "en"),
    ("Harvard Health", "https://www.health.harvard.edu/blog/feed", "健康", "en"),
    ("Medical News Today", "https://www.medicalnewstoday.com/rss", "健康", "en"),
    ("Healthline", "https://www.healthline.com/rss/health-news", "健康", "en"),
    ("Examine", "https://examine.com/feed/", "健康", "en"),
    ("Precision Nutrition", "https://www.precisionnutrition.com/feed", "健康", "en"),
    # 旅行 / 设计 / 文化
    ("Nomadic Matt", "https://www.nomadicmatt.com/feed/", "旅行", "en"),
    ("The Points Guy", "https://thepointsguy.com/feed/", "旅行", "en"),
    ("Atlas Obscura", "https://www.atlasobscura.com/feeds/latest", "旅行", "en"),
    ("Condé Nast Traveler", "https://www.cntraveler.com/feed/rss", "旅行", "en"),
    ("Travel + Leisure", "https://www.travelandleisure.com/rss", "旅行", "en"),
    ("Dezeen", "https://www.dezeen.com/feed/", "设计", "en"),
    ("Design Milk", "https://design-milk.com/feed/", "设计", "en"),
    ("Colossal", "https://www.thisiscolossal.com/feed/", "设计", "en"),
    ("It's Nice That", "https://www.itsnicethat.com/rss", "设计", "en"),
    ("Creative Boom", "https://www.creativeboom.com/feed/", "设计", "en"),
    ("AIGA Eye on Design", "https://eyeondesign.aiga.org/feed/", "设计", "en"),
    ("The Marginalian", "https://www.themarginalian.org/feed/", "文化", "en"),
    ("Literary Hub", "https://lithub.com/feed/", "文化", "en"),
    ("The Paris Review", "https://www.theparisreview.org/blog/feed/", "文化", "en"),
    ("Aeon", "https://aeon.co/feed.rss", "文化", "en"),
    ("Nautilus", "https://nautil.us/feed/", "科学", "en"),
    ("Longreads", "https://longreads.com/feed/", "文化", "en"),
    # 环境 / 游戏 / 影视 / 体育 / 国际
    ("Inside Climate News", "https://insideclimatenews.org/feed/", "环境", "en"),
    ("Yale Environment 360", "https://e360.yale.edu/feed", "环境", "en"),
    ("Carbon Brief", "https://www.carbonbrief.org/feed/", "环境", "en"),
    ("Polygon", "https://www.polygon.com/rss/index.xml", "游戏", "en"),
    ("Kotaku", "https://kotaku.com/rss", "游戏", "en"),
    ("IGN", "https://feeds.ign.com/ign/all", "游戏", "en"),
    ("Eurogamer", "https://www.eurogamer.net/feed", "游戏", "en"),
    ("Rock Paper Shotgun", "https://www.rockpapershotgun.com/feed", "游戏", "en"),
    ("PC Gamer", "https://www.pcgamer.com/rss/", "游戏", "en"),
    ("Game Developer", "https://www.gamedeveloper.com/rss.xml", "游戏", "en"),
    ("Variety", "https://variety.com/feed/", "影视", "en"),
    ("The Hollywood Reporter", "https://www.hollywoodreporter.com/feed/", "影视", "en"),
    ("Pitchfork", "https://pitchfork.com/rss/news/", "音乐", "en"),
    ("Rolling Stone", "https://www.rollingstone.com/feed/", "音乐", "en"),
    ("Stereogum", "https://www.stereogum.com/feed/", "音乐", "en"),
    ("Consequence", "https://consequence.net/feed/", "音乐", "en"),
    ("IndieWire", "https://www.indiewire.com/feed/", "影视", "en"),
    ("Screen Daily", "https://www.screendaily.com/rss", "影视", "en"),
    ("ESPN", "https://www.espn.com/espn/rss/news", "体育", "en"),
    ("BBC Sport", "https://feeds.bbci.co.uk/sport/rss.xml", "体育", "en"),
    ("BBC World", "https://feeds.bbci.co.uk/news/world/rss.xml", "国际", "en"),
    ("NPR News", "https://feeds.npr.org/1001/rss.xml", "国际", "en"),
    ("Al Jazeera", "https://www.aljazeera.com/xml/rss/all.xml", "国际", "en"),
    ("The Guardian World", "https://www.theguardian.com/world/rss", "国际", "en"),
    ("NYT World", "https://rss.nytimes.com/services/xml/rss/nyt/World.xml", "国际", "en"),
    ("Washington Post World", "https://feeds.washingtonpost.com/rss/world", "国际", "en"),
    ("DW English", "https://rss.dw.com/rdf/rss-en-all", "国际", "en"),
    ("France 24", "https://www.france24.com/en/rss", "国际", "en"),
    ("CNA", "https://www.channelnewsasia.com/api/v1/rss-outbound-feed?_format=xml", "国际", "en"),
    ("SCMP", "https://www.scmp.com/rss/91/feed", "国际", "en"),
    ("The Japan Times", "https://www.japantimes.co.jp/feed/", "国际", "en"),
    ("Korea Herald", "https://www.koreaherald.com/common/rss_xml.php?ct=020000000000", "国际", "en"),
    # 开发 / 云 / 开源
    ("Hacker News", "https://hnrss.org/frontpage", "开发", "en"),
    ("Lobsters", "https://lobste.rs/rss", "开发", "en"),
    ("The Changelog", "https://changelog.com/feed", "开发", "en"),
    ("web.dev", "https://web.dev/feed.xml", "开发", "en"),
    ("Chrome Developers", "https://developer.chrome.com/blog/feed.xml", "开发", "en"),
    ("Mozilla Hacks", "https://hacks.mozilla.org/feed/", "开发", "en"),
    ("V8 Blog", "https://v8.dev/blog/feed.xml", "开发", "en"),
    ("Rust Blog", "https://blog.rust-lang.org/feed.xml", "开发", "en"),
    ("Python Insider", "https://pythoninsider.blogspot.com/feeds/posts/default", "开发", "en"),
    ("Android Developers", "https://android-developers.googleblog.com/feeds/posts/default", "开发", "en"),
    ("Google Developers", "https://developers.googleblog.com/feeds/posts/default", "开发", "en"),
    ("Cloudflare Blog", "https://blog.cloudflare.com/rss/", "开发", "en"),
    ("Azure Blog", "https://azure.microsoft.com/en-us/blog/feed/", "开发", "en"),
    ("Google Cloud Blog", "https://cloudblog.withgoogle.com/rss/", "开发", "en"),
    ("Docker Blog", "https://www.docker.com/blog/feed/", "开发", "en"),
    ("GitHub Changelog", "https://github.blog/changelog/feed/", "开发", "en"),
    ("GitLab Blog", "https://about.gitlab.com/atom.xml", "开发", "en"),
    ("OpenSource.com", "https://opensource.com/feed", "开发", "en"),
    ("Fedora Magazine", "https://fedoramagazine.org/feed/", "开发", "en"),
    ("Ubuntu Blog", "https://ubuntu.com/blog/feed", "开发", "en"),
    ("Arch Linux News", "https://archlinux.org/feeds/news/", "开发", "en"),
    ("Hacker Noon", "https://hackernoon.com/feed", "开发", "en"),
    # AI / 研究
    ("KDnuggets", "https://www.kdnuggets.com/feed", "AI", "en"),
    ("MarkTechPost", "https://www.marktechpost.com/feed/", "AI", "en"),
    ("The Decoder", "https://the-decoder.com/feed/", "AI", "en"),
    ("TechCrunch AI", "https://techcrunch.com/category/artificial-intelligence/feed/", "AI", "en"),
    ("The Verge AI", "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml", "AI", "en"),
    ("Google Research", "https://research.google/blog/rss/", "AI", "en"),
    ("Apple Machine Learning", "https://machinelearning.apple.com/rss.xml", "AI", "en"),
    ("Amazon Science", "https://www.amazon.science/index.rss", "学术", "en"),
    ("The Gradient", "https://thegradient.pub/rss/", "AI", "en"),
    ("Import AI", "https://importai.substack.com/feed", "AI", "en"),
    ("Alignment Forum", "https://www.alignmentforum.org/feed.xml", "AI", "en"),
    ("LessWrong", "https://www.lesswrong.com/feed.xml", "文化", "en"),
    ("AI News", "https://www.artificialintelligence-news.com/feed/", "AI", "en"),
    ("Synced Review", "https://syncedreview.com/feed/", "AI", "en"),
    ("arXiv cs.AI (rss)", "https://rss.arxiv.org/rss/cs.AI", "学术", "en"),
    ("arXiv cs.LG (rss)", "https://rss.arxiv.org/rss/cs.LG", "学术", "en"),
    ("bioRxiv", "https://connect.biorxiv.org/biorxiv_xml.php?subject=all", "学术", "en"),
    ("medRxiv", "https://connect.medrxiv.org/medrxiv_xml.php?subject=all", "学术", "en"),
    ("Semantic Scholar Blog", "https://blog.semanticscholar.org/feed", "学术", "en"),
    ("OpenAlex Blog", "https://blog.openalex.org/feed", "学术", "en"),
    ("Crossref Blog", "https://www.crossref.org/blog/feed.xml", "学术", "en"),
    ("Scholarly Kitchen", "https://scholarlykitchen.sspnet.org/feed/", "学术", "en"),
    ("LSE Impact Blog", "https://blogs.lse.ac.uk/impactofsocialsciences/feed/", "学术", "en"),
    ("Nature Machine Intelligence", "https://www.nature.com/natmachintell.rss", "学术", "en"),
    ("Nature Human Behaviour", "https://www.nature.com/nathumbehav.rss", "学术", "en"),
    # 健康
    ("NIH News", "https://www.nih.gov/news-events/news-releases/rss.xml", "健康", "en"),
    ("WHO News", "https://www.who.int/rss-feeds/news-english.xml", "健康", "en"),
    ("CDC News", "https://tools.cdc.gov/api/v2/resources/media/316422.rss", "健康", "en"),
    ("Mayo Clinic", "https://www.mayoclinic.org/rss/all", "健康", "en"),
    ("Cleveland Clinic", "https://my.clevelandclinic.org/rss", "健康", "en"),
    ("NutritionFacts", "https://nutritionfacts.org/feed/", "健康", "en"),
    ("mindbodygreen", "https://www.mindbodygreen.com/rss", "健康", "en"),
    # 商业 / 财经
    ("Fortune", "https://fortune.com/feed/", "商业", "en"),
    ("Forbes", "https://www.forbes.com/real-time/feed2/", "商业", "en"),
    ("Business Insider", "https://www.businessinsider.com/rss", "商业", "en"),
    ("Quartz", "https://qz.com/rss", "商业", "en"),
    ("The Hustle", "https://thehustle.co/feed", "商业", "en"),
    ("HBR (http)", "http://feeds.hbr.org/harvardbusiness", "商业", "en"),
    ("Inc.com", "https://www.inc.com/rss", "商业", "en"),
    ("财新", "https://www.caixin.com/rss/", "财经", "zh"),
    ("经济观察报", "https://www.eeo.com.cn/rss/", "财经", "zh"),
    ("每日经济新闻", "https://www.nbd.com.cn/rss/", "财经", "zh"),
    ("证券时报", "https://www.stcn.com/rss/", "财经", "zh"),
    ("中国证券报", "https://www.cs.com.cn/rss/", "财经", "zh"),
    ("界面 RSS", "https://a.jiemian.com/index.php?m=article&a=rss", "商业", "zh"),
    ("36氪 快讯", "https://36kr.com/feed-newsflash", "商业", "zh"),
    ("虎嗅 http", "http://www.huxiu.com/rss/0.xml", "商业", "zh"),
    ("晚点LatePost", "https://www.latepost.com/rss", "商业", "zh"),
    # 国际
    ("The Conversation", "https://theconversation.com/global/articles.atom", "国际", "en"),
    ("ProPublica", "https://www.propublica.org/feeds/propublica/main", "国际", "en"),
    ("Rest of World", "https://restofworld.org/feed/latest/", "国际", "en"),
    ("Global Voices", "https://globalvoices.org/feed/", "国际", "en"),
    ("Foreign Policy", "https://foreignpolicy.com/feed/", "国际", "en"),
    ("Foreign Affairs", "https://www.foreignaffairs.com/rss.xml", "国际", "en"),
    ("The Diplomat", "https://thediplomat.com/feed/", "国际", "en"),
    ("Bellingcat", "https://www.bellingcat.com/feed/", "国际", "en"),
    ("Meduza", "https://meduza.io/rss/en/all", "国际", "en"),
    ("Kyiv Independent", "https://kyivindependent.com/feed/", "国际", "en"),
    ("Times of Israel", "https://www.timesofisrael.com/feed/", "国际", "en"),
    ("Arab News", "https://www.arabnews.com/rss.xml", "国际", "en"),
    ("Straits Times", "https://www.straitstimes.com/news/world/rss.xml", "国际", "en"),
    ("Bangkok Post", "https://www.bangkokpost.com/rss/data/topstories.xml", "国际", "en"),
    ("VnExpress", "https://e.vnexpress.net/rss/news.rss", "国际", "en"),
    ("The Hindu", "https://www.thehindu.com/news/feeder/default.rss", "国际", "en"),
    ("Indian Express", "https://indianexpress.com/feed/", "国际", "en"),
    ("CBC Top Stories", "https://www.cbc.ca/webfeed/rss/rss-topstories", "国际", "en"),
    ("ABC Australia", "https://www.abc.net.au/news/feed/51120/rss.xml", "国际", "en"),
    ("Le Monde", "https://www.lemonde.fr/rss/une.xml", "国际", "fr"),
    ("Spiegel International", "https://www.spiegel.de/international/index.rss", "国际", "en"),
    ("El País", "https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/portada", "国际", "es"),
    ("Global Times", "https://www.globaltimes.cn/rss/", "国际", "en"),
    # 体育
    ("Sky Sports", "https://www.skysports.com/rss/12040", "体育", "en"),
    ("ESPN Cricinfo", "https://www.espncricinfo.com/rss/content/story/feeds/0.xml", "体育", "en"),
    ("TalkSport", "https://talksport.com/feed/", "体育", "en"),
    # 游戏 / 影视
    ("VG247", "https://www.vg247.com/feed", "游戏", "en"),
    ("Destructoid", "https://www.destructoid.com/feed/", "游戏", "en"),
    ("Siliconera", "https://www.siliconera.com/feed/", "游戏", "en"),
    ("Nintendo Life", "https://www.nintendolife.com/feed", "游戏", "en"),
    ("Push Square", "https://www.pushsquare.com/feed", "游戏", "en"),
    ("GameSpot", "https://www.gamespot.com/feeds/mashup/", "游戏", "en"),
    ("Deadline", "https://deadline.com/feed/", "影视", "en"),
    # 设计 / 文化
    ("designboom", "https://www.designboom.com/feed/", "设计", "en"),
    ("Wallpaper", "https://www.wallpaper.com/rss", "设计", "en"),
    ("Creative Review", "https://www.creativereview.co.uk/feed/", "设计", "en"),
    ("Print Magazine", "https://www.printmag.com/feed/", "设计", "en"),
    ("Dwell", "https://www.dwell.com/rss", "设计", "en"),
    ("Architectural Digest", "https://www.architecturaldigest.com/feed/rss", "设计", "en"),
    ("Boing Boing", "https://boingboing.net/feed", "文化", "en"),
    ("Kottke", "https://kottke.org/rss/", "文化", "en"),
    ("Open Culture", "https://www.openculture.com/feed", "文化", "en"),
    ("3 Quarks Daily", "https://3quarksdaily.com/feed", "文化", "en"),
    # 旅行
    ("Lonely Planet", "https://www.lonelyplanet.com/news/feed/", "旅行", "en"),
    ("AFAR", "https://www.afar.com/rss", "旅行", "en"),
    ("Fodor's", "https://www.fodors.com/rss", "旅行", "en"),
    ("Skift", "https://skift.com/feed/", "旅行", "en"),
    ("TravelPulse", "https://www.travelpulse.com/rss", "旅行", "en"),
    ("Rick Steves", "https://www.ricksteves.com/rss/travel.xml", "旅行", "en"),
    ("马蜂窝", "https://www.mafengwo.cn/rss/", "旅行", "zh"),
    ("穷游网", "https://www.qyer.com/rss/", "旅行", "zh"),
    # 美食 / 生活
    ("Food & Wine", "https://www.foodandwine.com/feed", "美食", "en"),
    ("EatingWell", "https://www.eatingwell.com/feed", "美食", "en"),
    ("Taste of Home", "https://www.tasteofhome.com/feed/", "美食", "en"),
    ("Delish", "https://www.delish.com/rss", "美食", "en"),
    ("Martha Stewart", "https://www.marthastewart.com/feed", "生活", "en"),
    ("King Arthur Baking", "https://www.kingarthurbaking.com/feed", "美食", "en"),
    ("101 Cookbooks", "https://www.101cookbooks.com/feed", "美食", "en"),
    ("The Mediterranean Dish", "https://www.themediterraneandish.com/feed/", "美食", "en"),
    ("Downshiftology", "https://www.downshiftology.com/feed/", "美食", "en"),
    ("RecipeTin Eats", "https://www.recipetineats.com/feed/", "美食", "en"),
    ("Ambitious Kitchen", "https://www.ambitiouskitchen.com/feed/", "美食", "en"),
    ("Half Baked Harvest", "https://www.halfbakedharvest.com/feed/", "美食", "en"),
    ("Skinnytaste", "https://www.skinnytaste.com/feed/", "美食", "en"),
    ("The Spruce Eats", "https://www.thespruceeats.com/rss", "美食", "en"),
    ("Better Homes & Gardens", "https://www.bhg.com/rss", "生活", "en"),
    ("Country Living", "https://www.countryliving.com/rss", "生活", "en"),
    ("House Beautiful", "https://www.housebeautiful.com/rss", "生活", "en"),
    ("Treehugger", "https://www.treehugger.com/rss", "生活", "en"),
    ("好豆", "https://www.haodou.com/rss/", "美食", "zh"),
    ("香哈网", "https://www.xiangha.com/rss/", "美食", "zh"),
    ("天天美食", "https://www.ttmeishi.com/rss/", "美食", "zh"),
    ("生活妙招网", "https://www.lifeskill.cn/rss/", "生活", "zh"),
    # 中文科技补充
    ("快科技 http", "http://rss.mydrivers.com/rss.aspx?Tid=1", "科技", "zh"),
    ("中关村在线", "https://rss.zol.com.cn/news.xml", "科技", "zh"),
    ("差评", "https://www.chaping.com/feed", "科技", "zh"),
    ("新京报", "https://www.bjnews.com.cn/rss/", "综合", "zh"),
    ("中国日报中文", "https://cn.chinadaily.com.cn/rss/", "综合", "zh"),
    # 第二轮补源：生活、美食、环境、设计、学术
    ("小众软件", "https://www.appinn.com/feed/", "生活", "zh"),
    ("Carbon Brief", "https://www.carbonbrief.org/feed/", "环境", "en"),
    ("Creative Bloq", "https://www.creativebloq.com/feed", "设计", "en"),
    ("Yanko Design", "https://www.yankodesign.com/feed/", "设计", "en"),
    ("Saveur", "https://www.saveur.com/feed/", "美食", "en"),
    ("Nature Climate Change", "https://www.nature.com/nclimate.rss", "环境", "en"),
    ("PNAS", "https://www.pnas.org/action/showFeed?type=etoc&feed=rss&jc=pnas", "学术", "en"),
    ("Current Biology", "https://www.cell.com/current-biology/current.rss", "学术", "en"),
    ("TechXplore", "https://techxplore.com/rss-feed/", "科技", "en"),
    ("Medical Xpress", "https://medicalxpress.com/rss-feed/", "健康", "en"),
]

UA = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36"
)


def check(item):
    name, url, category, lang = item
    started = time.time()
    try:
        request = Request(url, headers={"User-Agent": UA, "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml, */*"})
        context = ssl.create_default_context()
        with urlopen(request, timeout=15, context=context) as response:
            raw = response.read(400_000)
            charset = response.headers.get_content_charset() or "utf-8"
            try:
                text = raw.decode(charset, errors="replace")
            except LookupError:
                text = raw.decode("utf-8", errors="replace")
            status = getattr(response, "status", 200)
        has_item = bool(re.search(r"<(item|entry)\b", text, re.I))
        item_count = len(re.findall(r"<(item|entry)\b", text, re.I))
        return {
            "name": name,
            "url": url,
            "category": category,
            "lang": lang,
            "status": status,
            "ok": status == 200 and has_item,
            "items": item_count,
            "ms": int((time.time() - started) * 1000),
        }
    except Exception as exc:  # noqa: BLE001
        return {
            "name": name,
            "url": url,
            "category": category,
            "lang": lang,
            "status": 0,
            "ok": False,
            "items": 0,
            "ms": int((time.time() - started) * 1000),
            "error": str(exc)[:120],
        }


def main():
    seen = set()
    unique = []
    for item in CANDIDATES:
        if item[1] in seen:
            continue
        seen.add(item[1])
        unique.append(item)

    results = []
    with ThreadPoolExecutor(max_workers=24) as pool:
        futures = [pool.submit(check, item) for item in unique]
        for future in as_completed(futures):
            results.append(future.result())

    live = [r for r in results if r["ok"]]
    dead = [r for r in results if not r["ok"]]
    live.sort(key=lambda r: (r["category"], r["name"]))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(
        json.dumps(
            {
                "version": 1,
                "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
                "sources": [
                    {k: r[k] for k in ("name", "url", "category", "lang")} for r in live
                ],
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )

    print(f"checked={len(results)} live={len(live)} dead={len(dead)}")
    by_category = {}
    for r in live:
        by_category[r["category"]] = by_category.get(r["category"], 0) + 1
    print("live by category:", json.dumps(by_category, ensure_ascii=False))
    print("\nDEAD:")
    for r in sorted(dead, key=lambda x: x["name"]):
        print(f"  {r['name']:<22} {r['status']} {r.get('error', '')[:70]} {r['url']}")

    if len(live) < 100:
        raise SystemExit(f"only {len(live)} live sources, need at least 100")


if __name__ == "__main__":
    main()
