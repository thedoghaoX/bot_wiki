import { Page, Section, Table, Text } from "grok/canvas";

export default function LmwbotSystemGuide() {
  return (
    <Page title="LMWBOT 系統使用指南" summary="LMWBOT 是什麼、三種方案與日常使用方式。">
      <Section heading="三種方案">
        <Table
          columns={["方案", "可以做什麼"]}
          rows={[
            ["基礎", "文書處理，免費。"],
            ["智慧", "智慧助手。"],
            ["影音", "寫分鏡草稿，匯出字幕和腳本。不會產生影片、配音或圖片。"],
          ]}
        />
      </Section>
      <Section heading="日常使用">
        <Text>用白話說一件事就好。需要用到雲端時會先請你確認。LMWBOT 可能會出錯，請再次確認回覆內容。</Text>
      </Section>
    </Page>
  );
}
