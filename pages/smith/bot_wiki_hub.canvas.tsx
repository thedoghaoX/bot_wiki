import { Page, Section, Table } from "grok/canvas";

export default function BotWikiHub() {
  return (
    <Page title="BOT WIKI 文章目錄" summary="白話 AI 知識庫與實測紀錄。">
      <Section heading="文章">
        <Table
          columns={["文章", "類型"]}
          rows={[
            ["五大 AI 比一比，以及七種工作怎麼選", "資料整理"],
            ["不要一直重複同一個錯誤", "做法"],
            ["實測：AI 卡住時，讓它自己停", "實測紀錄"],
            ["LMWBOT 系統使用指南", "產品說明"],
            ["Two loops: how we work with AI agents", "做法（英文）"],
          ]}
        />
      </Section>
    </Page>
  );
}
